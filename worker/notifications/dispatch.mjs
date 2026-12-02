import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getFirestore, FieldValue, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";

initializeApp({ credential: applicationDefault(), projectId: process.env.FIREBASE_PROJECT_ID });
const db = getFirestore();
const messaging = getMessaging();
const MAX_CAMPAIGNS_PER_RUN = 5;

async function refreshRecipientDirectory() {
  const { getAuth } = await import("firebase-admin/auth");
  const auth = getAuth();
  const devices = await db.collection("pushDevices").where("enabled", "==", true).limit(10000).get();
  const userIds = [...new Set(devices.docs.map((doc) => doc.get("userUid")).filter((uid) => typeof uid === "string" && uid.length > 0))];
  for (let offset = 0; offset < userIds.length; offset += 100) {
    const batch = db.batch();
    for (const uid of userIds.slice(offset, offset + 100)) {
      try {
        const user = await auth.getUser(uid);
        const label = user.displayName || user.email || ("مستخدم " + uid.slice(0, 8));
        batch.set(db.collection("notificationRecipients").doc(uid), { label, updatedAt: FieldValue.serverTimestamp() });
      } catch (error) { console.warn("Could not refresh notification recipient", uid, error?.message); }
    }
    await batch.commit();
  }
}
const MAX_DEVICES_PER_CAMPAIGN = 10000;

async function claim(ref) {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return false;
    const status = snap.get("status");
    const scheduledFor = snap.get("scheduledFor");
    const isDueScheduled =
      status === "scheduled" &&
      scheduledFor &&
      typeof scheduledFor.toMillis === "function" &&
      scheduledFor.toMillis() <= Date.now();
    if (status !== "queued" && !isDueScheduled) return false;
    tx.update(ref, { status: "sending", startedAt: FieldValue.serverTimestamp() });
    return true;
  });
}

async function sendCampaign(ref, campaign) {
  let accepted = 0, failed = 0, targetCount = 0, invalid = 0;
  const audience = campaign.audience ?? {};
  let query = db.collection("pushDevices").where("enabled", "==", true);
  if (audience.type === "user" && typeof audience.uid === "string") {
    query = query.where("userUid", "==", audience.uid);
  } else if (audience.type !== "all_opted_in") {
    throw new Error("INVALID_AUDIENCE");
  }

  const snapshot = await query.orderBy("__name__").limit(MAX_DEVICES_PER_CAMPAIGN + 1).get();
  const devices = snapshot.docs.filter((doc) => typeof doc.get("token") === "string" && doc.get("token").length > 0);
  if (devices.length > MAX_DEVICES_PER_CAMPAIGN) throw new Error("AUDIENCE_LIMIT_EXCEEDED");
  targetCount = devices.length;

  for (let offset = 0; offset < devices.length; offset += 500) {
    const batchDocs = devices.slice(offset, offset + 500);
    const result = await messaging.sendEachForMulticast({
      tokens: batchDocs.map((doc) => doc.get("token")),
      notification: { title: campaign.title, body: campaign.body },
      data: { campaignId: ref.id, type: "admin_announcement" },
      android: { priority: "high", notification: { channelId: "athaar_announcements" } },
      apns: { payload: { aps: { sound: "default" } } },
    });
    accepted += result.successCount;
    failed += result.failureCount;
    const cleanup = db.batch();
    let hasCleanup = false;
    result.responses.forEach((response, index) => {
      const code = response.error?.code ?? "";
      if (code.includes("registration-token-not-registered") || code.includes("invalid-registration-token")) {
        cleanup.delete(batchDocs[index].ref);
        invalid += 1;
        hasCleanup = true;
      }
    });
    if (hasCleanup) await cleanup.commit();
  }

  await ref.update({
    status: failed === 0 ? "completed" : "completed_with_errors",
    targetCount, acceptedByFcm: accepted, failedAtFcm: failed,
    invalidTokensRemoved: invalid, completedAt: FieldValue.serverTimestamp(),
    deliverySemantics: "fcm_accepted_not_device_delivery_confirmed",
    resultNote: "قبول FCM لا يثبت وصول الإشعار إلى الجهاز أو قراءته.",
  });
}

await refreshRecipientDirectory();

const queued = await db.collection("notificationCampaigns")
  .where("status", "==", "queued")
  .orderBy("createdAt", "asc")
  .limit(MAX_CAMPAIGNS_PER_RUN)
  .get();

const scheduled = await db.collection("notificationCampaigns")
  .where("status", "==", "scheduled")
  .orderBy("createdAt", "asc")
  .limit(MAX_CAMPAIGNS_PER_RUN * 2)
  .get();

const nowMs = Date.now();
const dueScheduled = scheduled.docs.filter((doc) => {
  const ts = doc.get("scheduledFor");
  return ts && typeof ts.toMillis === "function" && ts.toMillis() <= nowMs;
});

const pendingDocs = [...queued.docs, ...dueScheduled].slice(0, MAX_CAMPAIGNS_PER_RUN);

for (const doc of pendingDocs) {
  if (!(await claim(doc.ref))) continue;
  try {
    const campaign = doc.data();
    const createdAfter = Timestamp.fromMillis(Date.now() - 24 * 60 * 60 * 1000);
    const recentCampaigns = await db.collection("notificationCampaigns")
      .where("createdBy", "==", campaign.createdBy)
      .where("createdAt", ">=", createdAfter)
      .where("createdAt", "<=", campaign.createdAt)
      .limit(11)
      .get();
    if (recentCampaigns.size > 10) {
      await doc.ref.update({
        status: "failed",
        completedAt: FieldValue.serverTimestamp(),
        errorCode: "ADMIN_DAILY_LIMIT_EXCEEDED",
      });
      continue;
    }
    await sendCampaign(doc.ref, campaign);
    console.log("Processed campaign", doc.id);
  } catch (error) {
    console.error("Campaign failed", doc.id, error?.message ?? error);
    await doc.ref.update({
      status: "failed",
      completedAt: FieldValue.serverTimestamp(),
      errorCode: String(error?.message ?? "").slice(0, 80) || "DELIVERY_FAILED",
    });
  }
}
