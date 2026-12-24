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
