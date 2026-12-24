# SafelyGo: Plan

My design decisions, from my paper sketch. Anything under "Still to decide" is
not settled: ask me, do not guess.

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
- Fully illustrated campus map, like a video game map: buildings, roads, paths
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

## Still to decide

1. **Location on an illustrated map.** Real GPS will not line up with a made-up
   campus. Give me options, such as starting my pin at a building and moving it
   as I really move, or a clearly labeled demo mode
2. **The required API.** An illustrated map does not use a maps API, so this
   needs another one. My first idea is a notification service that alerts
   trusted contacts when someone starts sharing. Compare options, including cost
3. **Report categories**, and what a student fills in
4. **Timer choices** for location sharing
5. **How a student adds a trusted contact**, and whether that person must accept
6. **Colors** and overall look
7. **How the campus map gets drawn**

## Only after everything required works

Messages, Feedback, a 3D-style map mode, and the optional features in CLAUDE.md
