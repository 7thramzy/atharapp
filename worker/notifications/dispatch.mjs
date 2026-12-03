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

  await messaging.send({
    topic: TOPIC,
    notification: { title: campaign.title, body: campaign.body },
    data: { campaignId: ref.id, type: "admin_announcement" },
    android: {
      priority: "high",
      notification: { channelId: "athaar_announcements" },
    },
    apns: { payload: { aps: { sound: "default" } } },
  });

  await ref.update({
    status: "completed",
    targetCount: 0,
    acceptedByFcm: 1,
    failedAtFcm: 0,
    completedAt: FieldValue.serverTimestamp(),
    deliverySemantics: "fcm_topic_message_accepted_not_device_delivery_confirmed",
    resultNote:
      "قُبلت رسالة البث إلى موضوع FCM؛ لا يؤكد ذلك وصولها أو قراءتها على كل جهاز.",
  });
}

const queued = await db
  .collection("notificationCampaigns")
  .where("status", "==", "queued")
  .orderBy("createdAt", "asc")
  .limit(MAX_CAMPAIGNS_PER_RUN)
  .get();

const scheduled = await db
  .collection("notificationCampaigns")
  .where("status", "==", "scheduled")
  .orderBy("createdAt", "asc")
  .limit(MAX_CAMPAIGNS_PER_RUN * 2)
  .get();

const nowMs = Date.now();
const dueScheduled = scheduled.docs.filter((doc) =>
  isCampaignDueForDispatch(doc.data(), nowMs),
);

const pending = [...queued.docs, ...dueScheduled].slice(0, MAX_CAMPAIGNS_PER_RUN);
for (const doc of pending) {
  if (!(await claim(doc.ref))) continue;
  try {
    const campaign = doc.data();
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
    await sendCampaign(doc.ref, campaign);
    console.log("Accepted broadcast campaign", doc.id);
  } catch (error) {
    console.error("Campaign failed", doc.id, error?.message ?? error);
    await doc.ref.update({
      status: "failed",
      completedAt: FieldValue.serverTimestamp(),
      errorCode: String(error?.message ?? "").slice(0, 80) || "DELIVERY_FAILED",
    });
  }
}
