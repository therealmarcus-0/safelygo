// notify-contacts: tells a person's ACCEPTED trusted contacts when they start
// sharing their location, using Firebase Cloud Messaging (the required API).
//
// !! NOT YET RUN !!  This needs Deno, a Firebase project and a deployed
// Supabase function, none of which exist on the development machine. The pure
// logic in logic.ts is tested (node --test logic.test.ts). This file is the
// thin part that talks to the network. Test it once (see supabase/SETUP.md)
// before relying on it.
//
// It is started by a Supabase Database Webhook on INSERT into location_shares.
// It uses the service_role key, which Supabase provides to Edge Functions as a
// server-side secret. That key must NEVER be put in the Flutter app.
//
// PRIVACY: never print the webhook body. It contains the map position.
import { createClient } from "npm:@supabase/supabase-js@2";

import { buildMessage, cleanName, isDeadTokenResponse, secretsMatch, shouldNotify, type WebhookPayload } from "./logic.ts";

function base64Url(data: string | ArrayBuffer): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function pemToBytes(pem: string): ArrayBuffer {
  const body = pem.replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, "");
  const raw = atob(body);
  const bytes = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
  return bytes.buffer;
}

/** Trades the Firebase service account for a short-lived Google access token. */
async function googleAccessToken(account: { client_email: string; private_key: string }): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const unsigned =
    base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." +
    base64Url(JSON.stringify({
      iss: account.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(account.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${base64Url(signature)}`,
    }),
  });
  if (!res.ok) throw new Error("Could not get a Google access token");
  return (await res.json()).access_token as string;
}

Deno.serve(async (req) => {
  // 1. Only our own Database Webhook may call this (shared secret in a header).
  if (!secretsMatch(req.headers.get("x-webhook-secret"), Deno.env.get("WEBHOOK_SECRET"))) {
    return new Response("forbidden", { status: 403 });
  }

  const payload = (await req.json()) as WebhookPayload;
  if (!shouldNotify(payload)) return new Response("ignored");
  const ownerId = payload.record!.owner_id!;

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

  // 2. Who may be told: only contacts who ACCEPTED.
  const { data: links } = await db
    .from("trusted_contacts")
    .select("contact_id")
    .eq("owner_id", ownerId)
    .eq("status", "accepted");
  const contactIds = (links ?? []).map((l) => l.contact_id as string);
  if (contactIds.length === 0) return Response.json({ sent: 0 });

  const { data: tokens } = await db.from("device_tokens").select("token").in("user_id", contactIds);
  if (!tokens || tokens.length === 0) return Response.json({ sent: 0 });

  const { data: owner } = await db.from("profiles").select("full_name").eq("id", ownerId).maybeSingle();
  const ownerName = cleanName(owner?.full_name);

  // 3. Send through Firebase.
  const account = JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT")!);
  const accessToken = await googleAccessToken(account);
  const url = `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`;

  let sent = 0;
  for (const { token } of tokens) {
    const res = await fetch(url, {
      method: "POST",
      headers: { authorization: `Bearer ${accessToken}`, "content-type": "application/json" },
      body: JSON.stringify(buildMessage(ownerName, token as string)),
    });
    if (res.ok) {
      sent++;
    } else if (isDeadTokenResponse(res.status, await res.json().catch(() => null))) {
      await db.from("device_tokens").delete().eq("token", token); // app was uninstalled
    }
  }
  return Response.json({ sent });
});
