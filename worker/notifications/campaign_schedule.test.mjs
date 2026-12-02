import test from "node:test";
import assert from "node:assert/strict";
import {
  isCampaignDueForDispatch,
  isValidAudienceForDispatch,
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
  assert.equal(
    isValidAudienceForDispatch({ type: "user", uid: "user-123" }),
    true,
  );
  assert.equal(isValidAudienceForDispatch({ type: "user", uid: "" }), false);
  assert.equal(isValidAudienceForDispatch({ type: "public" }), false);
  assert.equal(isValidAudienceForDispatch(null), false);
});
