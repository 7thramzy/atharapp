import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getFirestore, FieldValue, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import {
  isCampaignDueForDispatch,
  isValidAudienceForDispatch,
} from "./campaign_schedule.mjs";

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.FIREBASE_PROJECT_ID,
});
const db = getFirestore();
const messaging = getMessaging();
const TOPIC = "athaar_admin_broadcasts";
const MAX_CAMPAIGNS_PER_RUN = 5;

async function claim(ref) {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists || !isCampaignDueForDispatch(snap.data(), Date.now())) {
      return false;
    }
    tx.update(ref, {
      status: "sending",
      startedAt: FieldValue.serverTimestamp(),
    });
    return true;
  });
}

async function sendCampaign(ref, campaign) {
  if (!isValidAudienceForDispatch(campaign.audience ?? {})) {
    throw new Error("UNSUPPORTED_AUDIENCE");
  }

  return messaging.send({
    topic: TOPIC,
    notification: { title: campaign.title, body: campaign.body },
    data: { campaignId: ref.id, type: "admin_announcement" },
    android: {
      priority: "high",
      notification: { channelId: "athaar_announcements" },
    },
    apns: { payload: { aps: { sound: "default" } } },
  });
}

async function markDeliveryUnknown(ref, errorCode, acceptedByFcm = 0) {
  try {
    await ref.update({
      status: "delivery_unknown",
      completedAt: FieldValue.serverTimestamp(),
      acceptedByFcm,
      errorCode: String(errorCode ?? "DELIVERY_OUTCOME_UNKNOWN").slice(0, 80),
      resultNote:
        "تعذر تأكيد نتيجة الإرسال. لن تُعاد المحاولة تلقائيًا لتجنب تكرار الإشعار؛ يلزم تحقق إداري قبل إعادة الإرسال.",
    });
  } catch (updateError) {
    console.error(
      "Could not persist delivery_unknown state; campaign remains sending",
      ref.id,
      updateError?.message ?? updateError,
    );
  }
}

const now = Timestamp.now();
const queued = await db
  .collection("notificationCampaigns")
  .where("status", "==", "queued")
  .orderBy("createdAt", "asc")
  .limit(MAX_CAMPAIGNS_PER_RUN)
  .get();

const scheduled = await db
  .collection("notificationCampaigns")
  .where("status", "==", "scheduled")
  .where("scheduledFor", "<=", now)
  .orderBy("scheduledFor", "asc")
  .limit(MAX_CAMPAIGNS_PER_RUN)
  .get();

const pending = [];
for (let index = 0; pending.length < MAX_CAMPAIGNS_PER_RUN; index += 1) {
  if (queued.docs[index]) pending.push(queued.docs[index]);
  if (scheduled.docs[index] && pending.length < MAX_CAMPAIGNS_PER_RUN) {
    pending.push(scheduled.docs[index]);
  }
}
for (const doc of pending) {
  if (!(await claim(doc.ref))) continue;

  const campaign = doc.data();
  try {
    if (!isValidAudienceForDispatch(campaign.audience ?? {})) {
      await doc.ref.update({
        status: "failed",
        completedAt: FieldValue.serverTimestamp(),
        errorCode: "UNSUPPORTED_AUDIENCE",
      });
      continue;
    }

    const createdAfter = Timestamp.fromMillis(Date.now() - 24 * 60 * 60 * 1000);
    const recent = await db
      .collection("notificationCampaigns")
      .where("createdBy", "==", campaign.createdBy)
      .where("createdAt", ">=", createdAfter)
      .where("createdAt", "<=", campaign.createdAt)
      .limit(11)
      .get();
    if (recent.size > 10) {
      await doc.ref.update({
        status: "failed",
        completedAt: FieldValue.serverTimestamp(),
        errorCode: "ADMIN_DAILY_LIMIT_EXCEEDED",
      });
      continue;
    }
  } catch (error) {
    console.error("Pre-send validation failed", doc.id, error?.message ?? error);
    await doc.ref.update({
      status: "failed",
      completedAt: FieldValue.serverTimestamp(),
      errorCode: String(error?.message ?? "PRE_SEND_VALIDATION_FAILED").slice(0, 80),
    });
    continue;
  }

  let messageId;
  try {
    messageId = await sendCampaign(doc.ref, campaign);
  } catch (error) {
    console.error("FCM send outcome is uncertain", doc.id, error?.message ?? error);
    await markDeliveryUnknown(doc.ref, error?.code ?? error?.message);
    continue;
  }

  try {
    await doc.ref.update({
      status: "completed",
      targetCount: 0,
      acceptedByFcm: 1,
      failedAtFcm: 0,
      fcmMessageId: messageId,
      completedAt: FieldValue.serverTimestamp(),
      deliverySemantics: "fcm_topic_message_accepted_not_device_delivery_confirmed",
      resultNote:
        "قُبلت رسالة البث إلى موضوع FCM؛ لا يؤكد ذلك وصولها أو قراءتها على كل جهاز.",
    });
    console.log("Accepted broadcast campaign", doc.id, messageId);
  } catch (error) {
    console.error("FCM accepted message but campaign status update failed", doc.id, error?.message ?? error);
    await markDeliveryUnknown(doc.ref, "FCM_ACCEPTED_STATUS_UPDATE_FAILED", 1);
  }
}
