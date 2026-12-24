// Pure helper functions for the notify-contacts Edge Function.
// No Deno or network code in here, so they can be tested with plain Node:
//   node --test supabase/functions/notify-contacts/logic.test.ts
//
// PRIVACY: nothing in this file (or index.ts) may print or log the webhook
// record, because it contains the person's map position.

/** What a Supabase Database Webhook sends. */
export interface WebhookPayload {
  type?: string;
  table?: string;
  schema?: string;
  record?: { owner_id?: string } | null;
}

/** Only a brand new share (an INSERT into location_shares) sends a notification. */
export function shouldNotify(p: WebhookPayload): boolean {
  return (
    p.type === "INSERT" &&
    p.schema === "public" &&
    p.table === "location_shares" &&
    typeof p.record?.owner_id === "string" &&
    p.record.owner_id.length > 0
  );
}

/** Compares two secrets without stopping at the first different character. */
export function secretsMatch(given: string | null, expected: string | undefined): boolean {
  if (!given || !expected || given.length !== expected.length) return false;
  let diff = 0;
  for (let i = 0; i < given.length; i++) diff |= given.charCodeAt(i) ^ expected.charCodeAt(i);
  return diff === 0;
}

/** A name that is safe to put in a notification. */
export function cleanName(name: string | null | undefined): string {
  const trimmed = (name ?? "").replace(/\s+/g, " ").trim().slice(0, 40);
  return trimmed.length > 0 ? trimmed : "A trusted contact";
}

/** The Firebase Cloud Messaging (HTTP v1) message for one phone. */
export function buildMessage(ownerName: string, token: string) {
  return {
    message: {
      token,
      notification: {
        title: "SafelyGo",
        body: `${cleanName(ownerName)} started sharing their location with you`,
      },
      // No position is ever put in a notification.
      data: { type: "location_share_started" },
      android: { priority: "HIGH" },
    },
  };
}

/**
 * Firebase says a token is dead (the app was uninstalled) with 404 and
 * UNREGISTERED. Only then do we delete it. A 400 INVALID_ARGUMENT means OUR
 * message was malformed, and deleting tokens for that would wipe everyone.
 */
export function isDeadTokenResponse(status: number, body: unknown): boolean {
  if (status !== 404) return false;
  const text = JSON.stringify(body ?? "");
  return text.includes("UNREGISTERED") || text.includes("NOT_FOUND");
}
