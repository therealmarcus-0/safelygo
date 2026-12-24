import assert from "node:assert/strict";
import { test } from "node:test";

import { buildMessage, cleanName, isDeadTokenResponse, secretsMatch, shouldNotify } from "./logic.ts";

test("only a new location_shares INSERT notifies", () => {
  const ok = { type: "INSERT", schema: "public", table: "location_shares", record: { owner_id: "u1" } };
  assert.equal(shouldNotify(ok), true);
  assert.equal(shouldNotify({ ...ok, type: "UPDATE" }), false); // moving the pin must not buzz anyone
  assert.equal(shouldNotify({ ...ok, type: "DELETE" }), false);
  assert.equal(shouldNotify({ ...ok, table: "reports" }), false);
  assert.equal(shouldNotify({ ...ok, schema: "other" }), false);
  assert.equal(shouldNotify({ ...ok, record: null }), false);
  assert.equal(shouldNotify({ ...ok, record: { owner_id: "" } }), false);
  assert.equal(shouldNotify({}), false);
});

test("the webhook secret must match exactly", () => {
  assert.equal(secretsMatch("abc123", "abc123"), true);
  assert.equal(secretsMatch("abc124", "abc123"), false);
  assert.equal(secretsMatch("abc12", "abc123"), false);
  assert.equal(secretsMatch(null, "abc123"), false);
  assert.equal(secretsMatch("abc123", undefined), false); // no secret configured = nobody gets in
  assert.equal(secretsMatch("", ""), false);
});

test("names are cleaned and capped", () => {
  assert.equal(cleanName("  Alice   Adams "), "Alice Adams");
  assert.equal(cleanName(""), "A trusted contact");
  assert.equal(cleanName(null), "A trusted contact");
  assert.equal(cleanName("x".repeat(100)).length, 40);
});

test("the notification says who, and never contains a position", () => {
  const m = buildMessage("Alice Adams", "tok123");
  assert.equal(m.message.token, "tok123");
  assert.equal(m.message.notification.body, "Alice Adams started sharing their location with you");
  const text = JSON.stringify(m);
  assert.equal(/"x"|"y"|latitude|longitude/i.test(text), false);
});

test("dead tokens are recognised so they can be deleted", () => {
  assert.equal(isDeadTokenResponse(404, { error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] } }), true);
  assert.equal(isDeadTokenResponse(200, {}), false);
  assert.equal(isDeadTokenResponse(500, { error: "UNREGISTERED" }), false); // server trouble is not a dead token
  assert.equal(isDeadTokenResponse(403, { error: "PERMISSION_DENIED" }), false);
  // A malformed message (our bug) must never make us delete everyone's tokens.
  assert.equal(isDeadTokenResponse(400, { error: { status: "INVALID_ARGUMENT" } }), false);
});
