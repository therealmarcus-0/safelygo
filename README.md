# SafelyGo

A student campus safety app for the BPA V05 Virtual Mobile Applications
competition (2026-27). It is an individual entry. The campus (Scholars
University) and every person, place and report in it are made up.

## What it does

- **Accounts:** sign up, log in, log out, reset a forgotten password.
- **Reports:** students send a safety report (category, building, description,
  optional photo). Everyone sees the category, building and status. Nobody but the
  sender and campus safety staff can see who sent it or what it said.
- **Live campus map:** a map drawn in code with a pin on each building that has an
  open report. Normal and Security modes, and a search bar.
- **Emergency contacts:** a directory of fake campus numbers (555-01xx).
- **Location sharing:** a student picks a timer and shares their spot on the map with
  trusted contacts they added. It is off by default, ends on its own, and can be
  stopped any time.
- **Admin panel:** staff see every report in full and move it from New to
  In Progress to Resolved.
- **Push notification (API):** the server function that tells trusted contacts
  "X started sharing their location" is written and its logic is tested.
  The Firebase half has not run yet.

## How it is built

| Part | What it is | Where |
|---|---|---|
| App | Flutter (Android first) | `lib/` |
| Database, login, realtime | Supabase (Postgres with Row Level Security) | `supabase/migrations/` |
| Push notification | Supabase Edge Function plus Firebase Cloud Messaging | `supabase/functions/notify-contacts/` |

The database, not the app, decides who may see what. Every table has Row Level
Security, and `supabase/tests/security_tests.sql` checks the rules.

## Run it

1. Set up the database once: follow `supabase/SETUP.md`.
2. Copy `.env.example` to `.env` and fill in the URL and the **publishable** key.
   Never put a secret or service_role key in the app (it refuses to start if you do).
3. `flutter run --dart-define-from-file=.env`

No Supabase yet? Preview with sample data: `flutter run -d linux -t tool/preview_main.dart`

## Checks

```
flutter analyze
flutter test
bash supabase/tests/run_local_tests.sh                       # needs podman
node --test supabase/functions/notify-contacts/logic.test.ts
```

## Project notes

`PLAN.md` (design decisions), `DECISIONS.md`, `LOG.md` (what was built and what
broke), `AI_USAGE.md` (which AI did what).
