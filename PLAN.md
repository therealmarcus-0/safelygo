# SafelyGo: Plan

My design decisions, from my paper sketch. Anything not listed under
"Decisions" is not settled: ask me, do not guess.

## Campus

**Scholars University** (fictional)

Buildings: Admissions, Chapel, Library, Data Sciences Department, Dorms (nice
apartment style)

## Who uses it

**Students** can submit reports, see report pins on the map, call emergency
contacts, and share their location with trusted contacts.

**Campus safety staff** can see every report in full, including who sent it, and
move it from New to In Progress to Resolved.

Everyone signs up as a student. Only I can make someone staff, from Supabase.

## Screens

**1. Login**
- Name and logo at the top
- "Continue with student email" and "Create account" buttons
- Forgot password link
- Privacy policy and terms links at the bottom

**2. Map**
- Campus map, like a video game map: buildings, roads, paths. Drawn in code
  first; my own illustration goes underneath in polish week (see Decisions, 7)
- Pins where reports happened. Tap one to see its category and status
- Search bar at the bottom that expands when tapped and finds buildings
- Mode selector on the side with Normal and Security modes. Security mode
  highlights reports and safety spots
- Real satellite and 3D views are out, because the campus is not a real place

**3. Reports**
- Three columns: New, In Progress, Resolved
- Students see category, location, and status only
- Button to submit a new report

**4. Security** (changes depending on who logs in)
- Students: call buttons, emergency contact directory, trusted contacts,
  location sharing
- Staff: the report board with full details and status controls. This is the
  admin panel

**5. Settings**
- Always reachable from the bottom of the screen

## Rules I decided

- Students never see who submitted a report. The database must enforce this,
  not just the screen
- Location sharing: the student picks a timer and can stop early
- Only the trusted contacts they picked can see a shared location
- All emergency contacts and phone numbers are fake. Never put 911 or any real
  number behind a button

## Decisions (answered Dec 24, 2026)

1. **Location on the illustrated map: both modes.**
   - *Live mode:* pick a starting building. The pin then moves by the phone's
     real GPS movement (distance and direction), converted to map space and kept
     inside the map edges.
   - *Demo mode* (clearly labeled "DEMO"): tap a building or drag the pin.
   - Only map x/y positions are ever saved, never real GPS coordinates.
2. **Required API: Firebase Cloud Messaging push.** A Supabase Edge Function
   sends "X started sharing their location" to accepted trusted contacts.
   Firebase credentials live in Edge Function secrets, never in the app.
3. **Reports.** Categories: Suspicious Activity, Theft, Harassment, Safety
   Hazard, Medical, Vandalism, Fire/Smoke, Other. The form has category,
   building, description (required, 500 characters max), when it happened
   (defaults to now), and an optional photo. Only the submitter and staff can
   see the photo, description, and submitter. The map pin goes at the chosen
   building.
4. **Sharing timer:** 15 min, 30 min, 1 hr, 2 hr, or "Until I arrive" (capped at
   2 hr). A Stop button is always shown.
5. **Trusted contacts:** add by student email; the other person must Accept or
   Decline. The lookup gives the same reply whether or not the email has an
   account. Contacts are one-way ("I share with you" does not mean you share with
   me).
6. **Look: "Night Watch" dark theme.** Navy #0F1B2D, teal #14B8A6, amber
   highlights, Material 3. Status colors: New = red, In Progress = amber,
   Resolved = green.
7. **Campus map:** drawn in code first (CustomPainter inside InteractiveViewer).
   In polish week my own illustration goes underneath at the same size. All
   positions are normalized (x and y from 0 to 1), so nothing moves when the art
   changes.

Other choices: any email can sign up (no school-domain restriction). Emergency
contacts and map places are seeded by SQL, not edited in the app.

## Database (Row Level Security on every table)

`is_staff()` is a security-definer helper that checks `profiles.role = 'staff'`.

| Table | Read | Write |
|---|---|---|
| `profiles` (id, full_name, role) | Own row; staff all; accepted contacts see each other's name | Signup trigger forces role `student`. User may edit own full_name only. Role can't be changed from the app (column rights revoked plus a trigger). I set staff in the dashboard |
| `places` (buildings, safety spots, x, y) | Any logged-in user | Nobody from the app (seeded) |
| `reports` (public half: category, place, status, created_at) | Any logged-in user | Insert only via `submit_report()`. Status updates: staff only |
| `report_details` (private half: reporter_id, description, occurred_at, photo_path) | Reporter and staff only | Written by `submit_report()` only |
| Storage `report-photos` (private) | Owner's folder and staff | Owner uploads to own folder; images only, 5 MB max |
| `emergency_contacts` (fake 555-01xx numbers) | Any logged-in user | Nobody from the app (seeded) |
| `trusted_contacts` (owner, contact, pending/accepted) | Either person in the pair | Created via `request_trusted_contact(email)`. Only the contact can accept. Either can delete (Decline or Remove) |
| `location_shares` (x, y, mode, started_at, expires_at; 2 hr max) | Owner, and accepted contacts only while not expired (`now()` checked in the policy) | Owner only. Row deleted on Stop; a pg_cron job clears expired rows every 5 min. No history is kept |
| `device_tokens` (FCM token) | Own row | Own row. The Edge Function reads tokens server-side |

Reports are split in two tables because Row Level Security works on whole rows:
keeping the private fields in a table students can't read means the database
itself hides who submitted a report.

Push flow: insert into `location_shares`, then a Database Webhook calls an Edge
Function, which looks up accepted contacts' tokens and calls FCM.

Planned dependencies (I approve each when its feature starts): `supabase_flutter`,
`geolocator`, `image_picker`, `firebase_core`, `firebase_messaging`,
`url_launcher`. Keys go in via `--dart-define-from-file`, publishable key only.

## Build order

1. Database: tables, policies, functions, bucket (Dec 25-26)
2. Sign up, log in, log out, password reset (Dec 26-27)
3. Submit and view reports, with photo (Dec 27-28)
4. Campus map with report pins, search, Normal/Security modes (Dec 28-29)
5. Emergency contact directory (Dec 29)
6. Trusted contacts, location sharing, FCM push (Dec 29 to Jan 1)
7. Admin panel (Jan 1-2)
8. Polish: illustrated map, Settings, privacy and terms, demo video (Jan 3-14)

Step 6 is the biggest, so required features may land around Jan 2 rather than
Dec 31. Deadline is Jan 15.

## Only after everything required works

Messages, Feedback, a 3D-style map mode, and the optional features in CLAUDE.md
