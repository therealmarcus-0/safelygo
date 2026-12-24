# LOG

## 2026-12-24: planning session (no app code written)

- Built: nothing in the app. Went through the 7 open questions in PLAN.md one at
  a time, then proposed database tables, access rules, and a build order. All
  were approved.
- Changed: PLAN.md ("Still to decide" replaced with decisions, database, and
  build order). Added DECISIONS.md, LOG.md, AI_USAGE.md.
- Broke: nothing. No code was run or tested, since none was written.
- Next: build order step 1, the database SQL, when Marcus says to start.

## 2026-12-24: build steps 1-3 (database, sign-in, reports)

**Built**
- Step 1, database: 5 migrations in `supabase/migrations/` (profiles/places/
  emergency contacts; reports split into a public and a private table, with photo
  bucket; trusted contacts; location sharing, device tokens, cleanup, realtime;
  sample campus). Every table has RLS in the file that creates it.
- Step 2, sign-in: login, create account, forgot password (6-digit emailed code,
  then new password), log out, privacy and terms pages, Night Watch theme, and a
  4-tab shell (Map and Security are "coming soon" placeholders).
- Step 3, reports: three-column board that updates live, and a form with
  category, building, description (500 max), time, and optional photo.

**How it was checked (run here, not just written)**
- `bash supabase/tests/run_local_tests.sh`: runs all 5 migrations on a throwaway
  Postgres 17 in Podman and acts as 7 fake people. 126 checks pass. I also broke 5
  rules on purpose (private details readable, expiry check removed, role column
  open, pending requests visible to sender, evidence photo deletable) and each
  made a test fail, so the tests are not just passing by default.
- `flutter analyze`: no issues. `flutter test`: 33 pass. `flutter build apk
  --debug`: builds.
- NOT checked: anything against the real Supabase project or a real phone
  (pg_cron schedule, storage policies on the real storage schema, Realtime,
  email delivery, the camera). These need you; see `supabase/SETUP.md`.

**What broke and how it was fixed**
- Your `.env` had a Supabase SECRET key under the name SUPABASE_ANON_KEY, and
  the dashboard page address instead of the API address. The secret key was
  never committed (checked all of git history). The app now uses
  SUPABASE_PUBLISHABLE_KEY and refuses to start if given a secret or
  service_role key. You need to edit `.env` (see SETUP.md).
- The category dropdown overflowed on a narrow screen (found by a test). Fixed
  with `isExpanded` and ellipsis.
- Two test mistakes of mine (a dropdown finder and fake photo bytes) fixed.
- The main Android manifest lacked the INTERNET permission, which would have
  broken release builds. Added.
- Reviewer findings fixed: `location_shares` now has a random primary key
  (Realtime sends a deleted row's key to every subscriber, which would have
  leaked who stopped sharing); photos attached to a sent report can no longer be
  deleted; a network error no longer deletes a photo that may belong to a
  saved report; map x/y are validated before insert so bad values never appear
  in error messages.
- Photo storage path is `<user id>/<report id>` with no `.jpg` (PLAN.md said
  `.jpg`; the type is set when uploading).

**Open**
- A student who sends a trusted-contact request can never see or cancel it
  while pending (this is what stops anyone learning whether an email has an
  account). See DECISIONS.md.
- Supabase with "Confirm email" off tells a new sign-up if the email is already
  registered. That is Supabase's own behavior, separate from the contact lookup.
- The secret-key check runs when the app starts. A key written into `.env` would
  still be compiled into a built APK, so keep secret keys out of `.env` entirely.
