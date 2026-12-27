# CLAUDE.md: SafelyGo

## What this is

SafelyGo is a student campus safety mobile app for BPA V05 Virtual Mobile
Applications (2026-27). It is an individual entry.

**Deadline: January 15, 2027, 11:59 p.m. ET.** Aim to have every required
feature working by December 31.

`PLAN.md` holds my design decisions. If it conflicts with this file on design,
PLAN.md wins. The hard rules below always apply.

## Required features (from the official brief)

1. External backend database
2. User registration and account recovery
3. Submit and view safety reports
4. Emergency contact directory
5. Real-time location sharing with trusted contacts
6. Live campus safety map
7. Admin panel where campus safety staff manage reports
8. At least one API (maps or SMS/notifications)

Optional in the brief: panic button, dispatch integration, push notifications,
anonymous reporting, PDF export. Do not start any of these until all eight
required features work. If I ask for one early, remind me of this rule.

## Stack

- Flutter, Android first
- Supabase for Postgres, auth, and realtime
- Map provider: not decided. Compare the options with me, including cost and
  whether a billing card is needed, before adding one

Ask before adding any dependency, and say what it is for.

## Hard rules

- The campus is fictional. Never reference any real school
  in names, UI, colors, data, comments, screenshots, or video.
- Fresh code only. Do not copy from or look at my other projects.
- Work only inside this folder.
- All sample people, places, and reports are invented.
- Never commit `.env`. Never use a Supabase secret or service_role key in the
  app. Never print keys.

## Database security

- Every table has Row Level Security enabled in the same SQL that creates it,
  with policies for who can read and write.
- Students can see what PLAN.md says they can see on the map and report list.
  Never expose who submitted a report to other students.
- A shared location is readable only by its owner and the contacts they chose,
  and only while sharing is on.
- Users must never be able to make themselves staff. Staff role is set by me in
  the Supabase dashboard and enforced by the database, not just the UI.
- Give me SQL to paste into the Supabase SQL editor, and save a copy of it in
  `supabase/migrations/`.
- Location sharing is off by default, stops when the user turns it off, and
  expires on its own. Never log coordinates.

## How to work with me

- I make the design decisions. When there is a real choice, give me two or
  three options with tradeoffs and let me pick.
- One feature at a time. Finish it, have me test it, then commit.
- After each feature, explain in plain language how it works and which files
  matter. I have to be able to explain this app to judges.
- Never say something works unless it was run. Tell me exactly what to tap and
  what I should see.
- Working first, pretty later.

## Logging (you own this, do not ask me)

At the end of every session, update these and include them in the commit:

- `AI_USAGE.md`: date, the exact model you are running as, what you did
- `LOG.md`: what was built, what broke, how it was fixed
- `DECISIONS.md`: choices I made and why

Record only what actually happened. I use AI_USAGE.md to fill out and sign the
BPA AI Usage and Documentation Form.

## Build order

1. Database tables, security policies, and roles
2. Sign up, log in, log out, password reset
3. Submit and view reports
4. Campus map showing reports
5. Emergency contact directory
6. Location sharing with trusted contacts
7. Admin panel
8. Polish and demo video

## Code layout and checks

- `lib/main.dart` starts the app (refuses to start with a missing, wrong, or
  secret Supabase key; see `lib/config.dart`). `lib/app.dart` has `AuthGate`
  (login vs app).
- `lib/data/` = models and repositories. Screens only talk to the abstract
  repositories in `repositories.dart`; `supabase_repositories.dart` is the real
  version. Tests swap in fakes (`test/fakes.dart`).
- `lib/screens/` = one folder per area (`auth/`, `reports/`, `map/`, `security/`).
  The map is drawn in code (`map/campus_layout.dart` has the building shapes and
  paths; positions are map units 0 to 1, same as the `places` table).
- `lib/services/sharing_controller.dart` runs MY location share for the whole app
  (timer, Live/Demo, stop on log out). Real GPS is converted in
  `lib/data/position_tracker.dart` and never leaves the phone.
- `lib/widgets/glass/` = the look: `GlassPanel` (frosted glass, optional "liquid"
  lens), `FauxGlass` (no blur, for lists), `GlassScaffold` (a screen on the moving
  aurora backdrop), `RollingNumber` (odometer digits), `GlassNavBar`, `showGlassSheet`,
  and `AmbientClock` (the one slow clock all background motion follows; it stands still
  when the phone's "Remove animations" is on). `shaders/liquid_refract.frag` is the lens;
  it needs Impeller and every panel falls back to plain frosted glass without it.
  The map's moving scenery is `lib/screens/map/campus_ambient_painter.dart`.
- `lib/screens/security/staff_board.dart` = the staff admin panel (only shown when the
  profile role is `staff`; the database is what really enforces it).
- `supabase/functions/notify-contacts/` = push notification function (logic tested
  with `node --test`, the Firebase part not yet run).
- Run the app: `flutter run --dart-define-from-file=.env` (`.env` needs
  SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY, see `.env.example`).
- `flutter_test_config.dart` (project root) turns "Remove animations" on for every
  test, so nothing loops. Tests of motion (`test/glass_test.dart`,
  `test/motion_app_test.dart`) turn it back on.
- Checks before any commit: `flutter analyze`, `flutter test`, and, if
  `supabase/` changed, `bash supabase/tests/run_local_tests.sh` (needs podman); if `supabase/functions/`
  changed, `node --test supabase/functions/notify-contacts/logic.test.ts`.
- Look at the screens without a phone: `flutter test tool/snapshots_test.dart` draws
  PNGs into `build/snapshots/` (real fonts). Sample data lives in `tool/sample_services.dart`.
- Preview with sample data (no Supabase needed): `flutter run -d linux -t tool/preview_main.dart`
  (add `--dart-define=PREVIEW_STAFF=true` for the staff view). Dev-only; never shipped.
- Database setup steps for Marcus: `supabase/SETUP.md`.
