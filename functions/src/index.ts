import { createHash } from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore, QueryDocumentSnapshot, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { logger } from "firebase-functions";

initializeApp();
const db = getFirestore();
const region = "us-central1";
const maxTitleLength = 80;
const maxBodyLength = 500;

type Audience =
  | { type: "all_opted_in" }
  | { type: "user"; uid: string };

function requireSignedIn(request: CallableRequest<unknown>): string {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "يجب تسجيل الدخول أولاً.");
  }
  return request.auth.uid;
}

function hasNotificationRole(token: Record<string, unknown>): boolean {
  const roles = token.roles;
  return Array.isArray(roles) &&
    (roles.includes("admin") || roles.includes("notification_manager"));
}

function requireAdmin(request: CallableRequest<unknown>): string {
  const uid = requireSignedIn(request);
  if (!request.auth || !hasNotificationRole(request.auth.token as Record<string, unknown>)) {
    throw new HttpsError("permission-denied", "لا تملك صلاحية إدارة الإشعارات.");
  }
  return uid;
}

function cleanText(value: unknown, max: number, field: string): string {
  if (typeof value !== "string") {
    throw new HttpsError("invalid-argument", `حقل ${field} مطلوب.`);
  }
  const result = value.trim();
  if (!result || result.length > max) {
    throw new HttpsError("invalid-argument", `تحقق من طول حقل ${field}.`);
  }
  return result;
}

export const registerPushDevice = onCall({ region }, async (request) => {
  const uid = requireSignedIn(request);
  const token = cleanText(request.data?.token, 4096, "token");
  const tokenHash = createHash("sha256").update(token).digest("hex");
  const preference = await db.doc(`pushPreferences/${uid}`).get();
  if (!preference.exists || preference.get("enabled") !== true) {
    throw new HttpsError("failed-precondition", "يجب تفعيل استقبال الإشعارات صراحةً قبل تسجيل الجهاز.");
  }
  await db.doc(`pushDevices/${tokenHash}`).set({
    token,
    userUid: uid,
    enabled: true,
    platform: typeof request.data?.platform === "string" ? request.data.platform.slice(0, 16) : "unknown",
    updatedAt: FieldValue.serverTimestamp(),
  }, { merge: true });
  await db.doc(`pushPreferences/${uid}`).set({
    enabled: true,
    updatedAt: FieldValue.serverTimestamp(),
  }, { merge: true });
  return { registered: true };
});

export const setPushPreference = onCall({ region }, async (request) => {
  const uid = requireSignedIn(request);
  const enabled = request.data?.enabled;
  if (typeof enabled !== "boolean") {
    throw new HttpsError("invalid-argument", "قيمة التفضيل غير صالحة.");
  }
  await db.doc(`pushPreferences/${uid}`).set({
    enabled,
    updatedAt: FieldValue.serverTimestamp(),
  }, { merge: true });
  if (!enabled) {
    const devices = await db.collection("pushDevices").where("userUid", "==", uid).get();
    for (let offset = 0; offset < devices.docs.length; offset += 450) {
      const batch = db.batch();
      devices.docs.slice(offset, offset + 450).forEach((doc) => batch.update(doc.ref, {
        enabled: false,
        updatedAt: FieldValue.serverTimestamp(),
      }));
      await batch.commit();
    }
  }
  return { enabled };
});

export const createNotificationCampaign = onCall({ region }, async (request) => {
  const uid = requireAdmin(request);
  const title = cleanText(request.data?.title, maxTitleLength, "title");
  const body = cleanText(request.data?.body, maxBodyLength, "body");
  const rawAudience = request.data?.audience as Audience | undefined;
  if (!rawAudience || !["all_opted_in", "user"].includes(rawAudience.type)) {
    throw new HttpsError("invalid-argument", "الجمهور المحدد غير صالح.");
  }
  const callerRoles = request.auth?.token.roles;
  const isFullAdmin = Array.isArray(callerRoles) && callerRoles.includes("admin");
  let audience: Audience;
  if (rawAudience.type === "user") {
    if (!isFullAdmin) {
      throw new HttpsError("permission-denied", "توجيه الإشعار لمستخدم محدد يتطلب دور admin.");
    }
    const targetUid = cleanText(rawAudience.uid, 128, "uid");
    if (targetUid === uid) {
      // Sending to self is allowed; the caller is still authenticated and authorized.
    }
    try {
      await getAuth().getUser(targetUid);
    } catch {
      throw new HttpsError("not-found", "لم يتم العثور على المستخدم المستهدف.");
    }
    audience = { type: "user", uid: targetUid };
  } else {
    audience = { type: "all_opted_in" };
  }

  const throttleRef = db.doc(`notificationAdminThrottle/${uid}`);
  const now = Timestamp.now();
  await db.runTransaction(async (transaction) => {
    const previous = await transaction.get(throttleRef);
    const lastSent = previous.get("lastCreatedAt") as Timestamp | undefined;
    if (lastSent && now.toMillis() - lastSent.toMillis() < 15_000) {
      throw new HttpsError("resource-exhausted", "انتظر قليلاً قبل إنشاء إشعار آخر.");
    }
    transaction.set(throttleRef, { lastCreatedAt: now });
  });

  const campaign = await db.collection("notificationCampaigns").add({
    title,
    body,
    audience,
    status: "queued",
    createdBy: uid,
    createdAt: FieldValue.serverTimestamp(),
    acceptedByFcm: 0,
    failedAtFcm: 0,
    targetCount: 0,
    resultNote: "نتائج قبول FCM لا تعني تأكيد وصول الإشعار إلى الجهاز.",
  });
  return { campaignId: campaign.id, status: "queued" };
});

export const listNotificationCampaigns = onCall({ region }, async (request) => {
  requireAdmin(request);
  const snapshot = await db.collection("notificationCampaigns")
    .orderBy("createdAt", "desc")
    .limit(50)
    .get();
  return {
    campaigns: snapshot.docs.map((doc) => {
      const data = doc.data();
      const createdAt = data.createdAt as Timestamp | undefined;
      return {
        id: doc.id,
        title: data.title,
        body: data.body,
        audience: data.audience,
        status: data.status,
        targetCount: data.targetCount ?? 0,
        acceptedByFcm: data.acceptedByFcm ?? 0,
        failedAtFcm: data.failedAtFcm ?? 0,
        createdBy: data.createdBy,
        createdAt: createdAt?.toDate().toISOString() ?? null,
        resultNote: data.resultNote,
      };
    }),
  };
});

export const deliverNotificationCampaign = onDocumentCreated(
  { document: "notificationCampaigns/{campaignId}", region, timeoutSeconds: 540, memory: "1GiB" },
  async (event) => {
    const campaignRef = event.data?.ref;
    const campaign = event.data?.data();
    if (!campaignRef || !campaign || campaign.status !== "queued") return;

    const claimed = await db.runTransaction(async (transaction) => {
      const current = await transaction.get(campaignRef);
      if (!current.exists || current.get("status") !== "queued") {
        return false;
      }
      transaction.update(campaignRef, {
        status: "sending",
        startedAt: FieldValue.serverTimestamp(),
      });
      return true;
    });
    if (!claimed) return;

    let accepted = 0;
    let failed = 0;
    let targetCount = 0;
    let invalidTokens = 0;
    try {
      const audience = campaign.audience as Audience;
      const query = audience.type === "user"
        ? db.collection("pushDevices").where("userUid", "==", audience.uid).where("enabled", "==", true)
        : db.collection("pushDevices").where("enabled", "==", true);

      let cursor: QueryDocumentSnapshot | undefined;
      while (true) {
        let page = query.orderBy("__name__").limit(500);
        if (cursor) page = page.startAfter(cursor);
        const devices = await page.get();
        if (devices.empty) break;
        cursor = devices.docs[devices.docs.length - 1];
        const tokens = devices.docs
          .map((doc) => ({ doc, token: doc.get("token") as string }))
          .filter((item) => typeof item.token === "string" && item.token.length > 0);
        if (targetCount + tokens.length > 10_000) {
          throw new Error("Audience exceeds the 10,000-device campaign safety limit.");
        }
        targetCount += tokens.length;
        if (tokens.length === 0) continue;

        const result = await getMessaging().sendEachForMulticast({
          tokens: tokens.map((item) => item.token),
          notification: { title: campaign.title, body: campaign.body },
          data: { campaignId: event.params.campaignId, type: "admin_announcement" },
          android: { priority: "high", notification: { channelId: "athaar_announcements" } },
          apns: { payload: { aps: { sound: "default" } } },
        });
        accepted += result.successCount;
        failed += result.failureCount;
        const batch = db.batch();
        let pageInvalidTokens = 0;
        result.responses.forEach((response, index) => {
          const code = response.error?.code ?? "";
          if (code.includes("registration-token-not-registered") ||
              code.includes("invalid-registration-token")) {
            batch.delete(tokens[index].doc.ref);
            invalidTokens += 1;
            pageInvalidTokens += 1;
          }
        });
        if (pageInvalidTokens > 0) await batch.commit();
      }

      await campaignRef.update({
        status: failed === 0 ? "completed" : "completed_with_errors",
        targetCount,
        acceptedByFcm: accepted,
        failedAtFcm: failed,
        invalidTokensRemoved: invalidTokens,
        completedAt: FieldValue.serverTimestamp(),
        deliverySemantics: "fcm_accepted_not_device_delivery_confirmed",
      });
      logger.info("Notification campaign processed", {
        campaignId: event.params.campaignId, targetCount, accepted, failed, invalidTokens,
      });
    } catch (error) {
      logger.error("Notification campaign failed", { campaignId: event.params.campaignId, error });
      await campaignRef.update({
        status: "failed",
        targetCount,
        acceptedByFcm: accepted,
        failedAtFcm: failed,
        completedAt: FieldValue.serverTimestamp(),
        errorCode: "DELIVERY_FAILED",
      });
    }
  },
);
