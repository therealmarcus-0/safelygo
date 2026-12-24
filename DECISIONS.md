# DECISIONS

Choices Marcus made, and why. Details are in PLAN.md.

## 2026-12-24: answers to the "Still to decide" list

| Question | Choice | Why |
|---|---|---|
| Location on the illustrated map | Both: Live (GPS movement from a starting building) and a labeled DEMO mode | Live mode feels real; demo mode is reliable for the video. Only map x/y is saved, never real GPS |
| Required API | Firebase Cloud Messaging push | A real phone notification, free, no billing card. Sent from a Supabase Edge Function so no secret is in the app |
| Report categories and form | 8 categories, description, time, optional photo | Gives staff more to act on. Photos need private storage with its own security rules |
| Sharing timer | 15m / 30m / 1h / 2h, plus "Until I arrive" (capped at 2h) | One-tap options for a safety moment; the cap stops forgotten shares |
| Adding trusted contacts | Student email lookup, other person must accept | Consent on both sides. The lookup must not reveal whether an email has an account |
| Colors and look | "Night Watch" dark: navy, teal, amber | Calm, reads as a safety app, good at night |
| Drawing the map | Drawn in code first, my own illustration later | Every feature works first; coordinates stay the same when the art goes in |

Also decided with the plan: reports are split into a public table and a private
table so the database hides who submitted them; any email can sign up; trusted
contacts are one-way; emergency contacts and places are seeded by SQL.

## 2026-12-24: choices the AI made while building (not yet confirmed by Marcus)

These were not on your list, so Claude picked a default. Change any you dislike.

| Choice | Why |
|---|---|
| Password reset uses a 6-digit emailed code, not a link | Links need Android deep-link setup; a code works everywhere and is easy to demo |
| Passwords must be 8+ characters | Supabase's default is weaker |
| Pending trusted-contact requests are invisible to the sender | Otherwise a pending row would reveal that the email has an account |
| Limits: 10 reports/hour, 20 contact lookups/hour per person | Stops spam and email-guessing |
| Location sharing timer is sent as minutes, the server computes the end time | A modified app cannot forge a longer timer; hard cap 120 minutes |
| Only x/y can be updated during sharing; restarting replaces the share | The timer cannot be extended by editing |
| Report photos: JPEG/PNG, 5 MB, private; attached photos cannot be deleted | Evidence should not vanish |
| Packages added: `supabase_flutter`, `image_picker` | Both were in the approved plan |

## Needs your decision

**Cancelling a trusted-contact request.** Right now, if you mistype an email
or change your mind, you cannot see or cancel the pending request, and the other
person could accept it months later and then see your pin whenever you share.
Options: (A) leave it, since it is simple and private; (B) add a "cancel request"
action that gives the same reply whether or not the email exists; (C) pending
requests expire after 7 days. Recommended: C (smallest, no new screen).
