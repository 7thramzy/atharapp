import test from "node:test";
import assert from "node:assert/strict";
import {
  isCampaignDueForDispatch,
  isValidAudienceForDispatch,
  selectPendingCampaigns,
} from "./campaign_schedule.mjs";

test("dispatches queued campaigns immediately", () => {
  assert.equal(
    isCampaignDueForDispatch({ status: "queued" }, 1_000_000),
    true,
  );
});

test("never dispatches draft, cancelled, completed, or sending campaigns", () => {
  for (const status of ["draft", "cancelled", "completed", "sending", "failed"]) {
    assert.equal(isCampaignDueForDispatch({ status }, 1_000_000), false);
  }
});

test("dispatches scheduled campaigns only when scheduledFor <= nowMs", () => {
  const now = 2_000_000;
  assert.equal(
    isCampaignDueForDispatch(
      { status: "scheduled", scheduledFor: { toMillis: () => now + 60_000 } },
      now,
    ),
    false,
  );
  assert.equal(
    isCampaignDueForDispatch(
      { status: "scheduled", scheduledFor: { toMillis: () => now } },
      now,
    ),
    true,
  );
  assert.equal(
    isCampaignDueForDispatch(
      { status: "scheduled", scheduledFor: { toMillis: () => now - 1_000 } },
      now,
    ),
    true,
  );
  assert.equal(
    isCampaignDueForDispatch({ status: "scheduled" }, now),
    false,
  );
});

test("validates supported audience objects", () => {
  assert.equal(isValidAudienceForDispatch({ type: "all_opted_in" }), true);
  assert.equal(isValidAudienceForDispatch({ type: "user", uid: "user-123" }), false);
  assert.equal(isValidAudienceForDispatch({ type: "all_opted_in", extra: true }), true);
  assert.equal(isValidAudienceForDispatch({ type: "public" }), false);
  assert.equal(isValidAudienceForDispatch(null), false);
});

test("selects queued and scheduled campaigns fairly without exceeding the limit", () => {
  const queued = ["q1", "q2", "q3", "q4"];
  const scheduled = ["s1", "s2", "s3", "s4"];
  assert.deepEqual(selectPendingCampaigns(queued, scheduled, 5), [
    "q1", "s1", "q2", "s2", "q3",
  ]);
});

test("selectPendingCampaigns terminates when fewer than the limit are available", () => {
  assert.deepEqual(selectPendingCampaigns(["q1"], ["s1"], 5), ["q1", "s1"]);
  assert.deepEqual(selectPendingCampaigns([], ["s1"], 5), ["s1"]);
  assert.deepEqual(selectPendingCampaigns(["q1"], [], 5), ["q1"]);
  assert.deepEqual(selectPendingCampaigns([], [], 5), []);
});

test("selectPendingCampaigns handles invalid and fractional limits safely", () => {
  assert.deepEqual(selectPendingCampaigns(["q1"], ["s1"], 0), []);
  assert.deepEqual(selectPendingCampaigns(["q1"], ["s1"], -1), []);
  assert.deepEqual(selectPendingCampaigns(["q1"], ["s1"], Number.NaN), []);
  assert.deepEqual(selectPendingCampaigns(["q1", "q2"], ["s1"], 1.8), ["q1"]);
});
