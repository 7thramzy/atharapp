export function toEpochMillis(ts) {
  if (!ts) return null;
  if (typeof ts === "number" && Number.isFinite(ts)) return ts;
  if (ts instanceof Date) return ts.getTime();
  if (typeof ts.toMillis === "function") return ts.toMillis();
  if (typeof ts === "string") {
    const parsed = Date.parse(ts);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

export function isCampaignDueForDispatch(campaign, nowMs = Date.now()) {
  if (!campaign || typeof campaign !== "object") return false;
  if (campaign.status === "queued") return true;
  if (campaign.status === "scheduled") {
    const scheduledMs = toEpochMillis(campaign.scheduledFor);
    return scheduledMs !== null && scheduledMs <= nowMs;
  }
  return false;
}

export function isValidAudienceForDispatch(audience) {
  return Boolean(audience && typeof audience === "object" && audience.type === "all_opted_in");
}
