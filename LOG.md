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

## 2026-12-24: build steps 4-6 (map, emergency directory, sharing)

**Built**
- Step 4, map: drawn in code (paths, buildings, trees) inside a pan/zoom view.
  Report pins sit in a ring around their building (max 6, then "+N"). Normal mode
  shows open reports; Security mode adds safety spots, resolved reports and a glow
  on busy buildings. Search bar at the bottom expands, finds buildings and safety
  spots, zooms to the pick. Tap a building or pin for details.
- Step 5, emergency directory: big call button plus the full list. Only fake
  555-0100..0199 numbers can be dialed (checked in the app AND the database), and
  the phone's dialer opens with the number typed in; you still press call.
  Staff see a placeholder until step 7.
- Step 6a, trusted contacts: add by email, accept/decline requests, remove.
- Step 6b, location sharing: Live mode (real movement converted to map
  positions; the phone's coordinates never leave it) and Demo mode (tap the map
  or hold-and-drag your pin). Timers 15 min / 30 min / 1 h / 2 h / Until I arrive
  (max 2 h). Contacts' pins show with their name; demo pins say DEMO.
  Logging out stops sharing first.
- Step 6c, push: server function written + logic tested; app side NOT started
  (needs your Firebase project, see SETUP.md section 6).

**How it was checked**
- `flutter analyze` clean; `flutter test` 104 pass; database tests 126 pass;
  `node --test` 5 pass; Android debug APK builds.
- I rendered the map to an image and looked at it. That found the mode selector
  would have covered the Data Sciences building (moved to the top-right).
- Regression tests were checked by removing each fix: all three failed as expected.
- NOT checked: a real phone (GPS, permission prompts, camera, dialer, how the
  map feels), the real Supabase project, Realtime, and the push function.

**What broke and how it was fixed**
- A regex I wrote with an escaped `$` would have rejected every phone number
  (caught by reading the file after a Python warning, now covered by a test).
- `setState(() => x = future)` in 5 retry buttons (returns a Future, which
  Flutter forbids). Found by a test; all 5 fixed.
- Tests: ambiguous "Security" finder, test timers needing explicit cleanup.
- Reviewer, blocking: (1) a removed contact's frozen pin stayed on the map
  (no live event exists for a removed link) -> pins are drawn only for people who
  are still accepted contacts, re-checked every 30 s; (2) a slow start/load could
  finish after log out and turn sharing back on -> a generation counter makes late
  replies give up.
- Reviewer, smaller, all fixed: Stop now asks the server first and keeps showing
  ON if it fails (logout then asks "Log out anyway?"); a share that is expired by
  the phone's clock but still on the server gets deleted; only 404 UNREGISTERED
  counts as a dead push token (a bad message must not delete everyone's tokens).

**Open / known limits**
- Live mode only tracks while SafelyGo is open (no background location).
- A contact's pin can lag up to 30 s after they are removed.
- Push needs Firebase (you), then the app code (me).

## 2026-12-24: build step 7 (staff admin panel)

**Built**
- Staff see a different Security tab: three tabs (New / In Progress / Resolved,
  with counts). Each card shows category, building, time, who sent it, what they
  wrote, and a photo marker. Tapping opens the full report with the photo and a
  New / In Progress / Resolved switch. The board and the Map follow live.
- Students never get this screen, and the database independently refuses their
  queries (private details come back empty; status updates change nothing).

**How it was checked**
- `flutter analyze` clean; `flutter test` 110 pass; Android debug APK builds.
- Removing the "is this person staff?" check makes the "students never get the
  staff board" test fail, as it should. Staff-only reading and status changes are
  also covered by the database tests (126 checks, unchanged this step).
- Not independently reviewed by the Opus reviewer: no database changes, and
  the screen only calls things the database already restricts.
- NOT checked: on a real phone with a real staff account.

**What broke**
- The board listened to the same live stream twice, which a stream usually does
  not allow (found by tests; now one subscription).

**Where things stand against the 8 required features**
1 database, 2 sign-up and recovery, 3 reports, 4 emergency directory, 5 location
sharing, 6 live campus map, 7 admin panel: built and tested here, not yet tried
on a phone. 8 (the required API): the push notification function is written but
NOT finished: it needs your Firebase project, then the app code (SETUP.md, 6).
Until that works, required feature 8 is not met.

## 2026-12-24: visual refresh, preview mode, public repo

**Why:** Marcus's first look at the preview felt "janky" (map, overall look, layout
in a wide window).

**Built / changed**
- **Dev tools (never shipped):** `tool/preview_main.dart` runs the real screens on
  sample data (`flutter run -d linux -t tool/preview_main.dart`);
  `tool/snapshots_test.dart` draws screens to pictures in `build/snapshots/` with
  real fonts, so the look can be checked without a phone.
- **Map redrawn:** per-building colors, shadows, roofs, lit windows, doors, a
  chapel steeple, a dish on Data Sciences, stone paths with edges, a dashed road,
  a pond, flower beds, shaded trees, a campus wall, name labels on dark pills, and
  grass that fills the whole screen (no empty bands). The mode switch is now a
  small pill at the top instead of a card over the buildings.
- **Theme:** flat bordered cards (the old heavy shadows looked like black outlines),
  consistent title/body sizes, teal buttons and nav highlight, focus rings on
  fields, icon section headers on the Security screen, soft glow on the login.
- **Wide windows:** the app stays phone-shaped (440 px) and centered instead of
  stretching (`PhoneFrame` in `lib/app.dart`). Phones are unaffected.
- Public GitHub repo created: https://github.com/therealmarcus-0/safelygo.

**Repository safety steps before going public**
- Scanned tracked files and the full history for keys: none (the `sb_secret_`
  matches are only the prefix inside the safety guard and its tests).
- CLAUDE.md named a real school in the "never reference" rule. At Marcus's choice
  the line was reworded in every commit (history rewritten before anything was
  pushed; a local backup branch `backup-before-scrub` still holds the old
  version and was NOT pushed).

**What broke / found while checking pictures**
- Buttons' text vanished in renders because I gave them a text style without the
  font name; fixed by naming Roboto.
- The old map labels never named a font either.

**Checked:** analyzer clean, 110 tests, a picture of every main screen.
**NOT checked:** how it feels on a real phone (touch targets, scrolling speed),
and a real Android screen's proportions.


## 2026-12-26: UI redesign "Night Watch Glass" (visual only, not committed yet)

**Built**
- A glass kit in `lib/widgets/glass/`: frosted `GlassPanel` (blur, tinted fill, bright rim,
  a glint of light sliding across now and then), an optional "liquid" lens (shader
  `shaders/liquid_refract.frag`, Impeller only, with automatic fallback to plain frosted
  glass), cheap `FauxGlass` for lists, a moving aurora backdrop (`GlassScaffold`), a
  floating glass nav bar, glass bottom sheets, rolling odometer numbers, press-down
  buttons, a pulsing glow, and one slow shared clock (`AmbientClock`).
- Every screen restyled in one pass: login and the whole sign-up/reset flow, Map, Reports,
  Security (student and staff), staff report detail, report form, Settings. Entrance
  animations, tab fade, pins that pop in, new reports that send out a ring, people on the
  map with radar rings, a stats pill on the map ("10 new, 1 in progress") with rolling
  numbers, rolling counts in the Reports columns and the staff tabs, and a draining ring
  with a rolling countdown while sharing.
- The map got much richer: grass texture, hedge and gate, paving, zebra crossing, car park
  with cars, fountain, benches, lamp posts, bushes, a pond with stones, reeds and a dock,
  deeper building shadows, roof shingles, brick courses, window glow, and a feature for each
  building (library columns and steps, chapel rose window and belfry, solar panels and an
  antenna on Data Sciences, a portico on Admissions, balconies and chimneys on the dorms).
  A second, animated layer draws swaying trees, drifting cloud shadows, shimmering water, the
  fountain spray, breathing lamp light, a waving flag, a blinking antenna light and fireflies.
  The still drawing is kept in its own layer and is not redrawn every frame.
- New package: `flutter_animate` (approved).

**How it was checked (run here)**
- `flutter analyze`: clean. `flutter test`: 125 pass (110 old, 15 new). `flutter build apk
  --debug`: builds, and the compiled shader is inside the APK.
- New tests: rolling numbers (rolls, settles, screen-reader label, 9 to 10), motion on/off,
  glass panel fallback and taps, the shader compiles (breaking it on purpose makes the build
  fail with a clear message), the whole app running 15+ seconds with motion ON (this found a
  real bug, see below), and scenery staying off buildings and safety spots (checked by
  putting a lamp inside the library on purpose).
- Looked at a picture of every screen (`flutter test tool/snapshots_test.dart`), plus the
  sheet, sharing-on, form and staff-detail screens. Ran the Linux preview for a minute with
  no errors in the console.
- Reviewed by the separate Opus reviewer: PASS, nothing blocking. It also tried large text
  sizes (up to 2x) on small screens and found no new overflows.

**What broke and how it was fixed**
- The floating glass nav bar covered the Submit button and the map's search bar. Tests caught
  it. Each tab now leaves room for the bar.
- The big countdown digits overflowed the ring (found by the motion-on test; real phones with
  a large text size would hit it too). They now scale down to fit.
- The map's mode switch first used fixed-width buttons, which overflowed in tests; it now sizes
  both halves to the wider one.
- Two test finders used "the first CustomPaint is the map". The map drawing now has the key
  `campus-canvas` and the two finders use it (assertions unchanged).
- I ran `dart format` on a whole folder, which rewrote unrelated lines. I reverted the map
  file and redid only my changes. Some auth files still carry a little formatting noise.

**NOT checked (needs your phone)**
- The liquid lens itself (the test engine has no Impeller). If it does not show, run once
  with `flutter run --enable-impeller` and look at the nav bar's edges.
- Frame rate, heat and battery with blur plus the moving background (reviewer's advice: if
  it stutters on a mid-range phone, slow the background clock).
- Possible cosmetic issues the reviewer could not rule out on Impeller: glass that shows
  stale content behind it because all panels share one blurred copy of the screen (check:
  scroll the Security tab so cards pass under the nav bar), a bright band along the nav bar's
  bottom edge, and glass looking flat for about 0.4 s while a card fades in.
- Whether "Remove animations" on the phone really freezes the motion.
- Not touched: Firebase push, `.env`, and pasting the SQL are still your open items.


## 2026-12-27: Checks and docs (no database yet)

Marcus asked me to do everything that needs no input from him.

**Checked (run here)**
- `flutter analyze`: clean. `flutter test`: 125 pass. `flutter build apk --debug`: builds.
- `bash supabase/tests/run_local_tests.sh`: ALL SECURITY TESTS PASSED.
  `node --test supabase/functions/notify-contacts/logic.test.ts`: 5 of 5 pass.
- Read `lib/data/supabase_repositories.dart` against the migrations: every table, column and
  function name it uses exists (`submit_report`, `request_trusted_contact`,
  `start_location_sharing`, the column-level grants, and the realtime publication). This is a
  reading check only; it was NOT run against the real Supabase project.
- Searched tracked files for keys and secrets (none), real-school wording (none), and logging of
  coordinates (none). Android permissions are INTERNET and location only.
- `.env` has the URL set and no secret key; `SUPABASE_PUBLISHABLE_KEY` is still empty.

**Written**
- `README.md`: replaced the default Flutter text with what the app is, how it is built and how to run it.
- `DEMO_SCRIPT.md`: draft video scenes and short answers to likely judge questions.

**Still blocked on Marcus:** the publishable key, pasting the 5 SQL files, the Firebase project,
phone checks, his illustrated map, and the three open decisions in DECISIONS.md.

**Later the same day:** launched the sample-data preview (`flutter run -d linux -t tool/preview_main.dart`)
because `SUPABASE_PUBLISHABLE_KEY` is still empty, so the real app cannot start. It built and
ran with no errors in the log; the window itself was not inspected by the AI.

### Where we stopped (2026-12-27) and where to start tomorrow
State: everything is committed and pushed; analyze, 125 tests, database security tests and
the APK build all pass. Nothing has run against the real Supabase project or a phone.

Start here, in this order (each needs Marcus):
1. Paste the `sb_publishable_` key into `.env` (`SUPABASE_PUBLISHABLE_KEY=` is still empty).
   Roll the old secret key in the Supabase dashboard too.
2. Paste the 5 SQL files from `supabase/migrations/` (order in `supabase/SETUP.md`), then set the
   auth options in SETUP.md section 3.
3. `flutter run --dart-define-from-file=.env`, then walk through SETUP.md section 7 and report
   anything that looks wrong. Expect bugs: this is the first real run.
4. Create the Firebase project and add `android/app/google-services.json` (do not commit it).
Then: phone checks of the glass UI, answer the 3 open decisions in DECISIONS.md, his illustrated
map, demo video (`DEMO_SCRIPT.md`), BPA AI Usage form.
Dates: all 8 features by Dec 31 (target); submission Jan 15, 2027, 11:59 p.m. ET.
