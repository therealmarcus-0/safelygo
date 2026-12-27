# Demo video script and judge talking points

A draft for the polish phase. Everything below is true of the app as built, but
the video itself needs a working database and a phone, so **record nothing until
`supabase/SETUP.md` is done and every step in section 7 of it passes.**
Fill in the `[ ]` timing boxes after a practice run. Keep the video short;
check the official brief for the length limit before recording.

## Setup before recording
- Two accounts: a student (A), a second student (B), and A or a third as staff.
- Use only fake data. Sample names and reports must be invented. No real school anywhere on screen.
- Turn on Do Not Disturb. Show the phone screen only.
- Put B on a second phone or an emulator side by side if possible.

## Scenes
1. **Intro (10 s).** Login screen. "SafelyGo helps students at a campus report problems and
   stay connected to people they trust." Say the campus is fictional.
2. **Sign up and log in (15 s).** Create account, land on the map. (Feature 2.)
3. **Map (20 s).** Pins on buildings, tap one for category and status, search "Library",
   switch to Security mode to show safety spots. (Feature 6.)
4. **Submit a report (25 s).** Reports tab, Submit a report, pick category and building, type,
   add a photo, Send. The card appears in New and a pin appears on the map. (Feature 3.)
5. **Privacy (15 s).** As B, show the same report with no sender. "The database hides this,
   not just the screen." (Feature 1.)
6. **Emergency contacts (10 s).** Security tab, the directory. Say the numbers are fake. (Feature 4.)
7. **Location sharing (35 s).** A adds B as a trusted contact, B accepts. A picks Demo, a
   building and 15 min, Start sharing. B sees A's pin move. A taps Stop and the pin goes away.
   Say: sharing is off by default, expires by itself, and only chosen contacts see it. (Feature 5.)
8. **Notification (10 s).** The "started sharing" push on B's phone. (Feature 8.)
   **Only include this once Firebase works. Otherwise leave it out and do not claim it.**
9. **Admin panel (25 s).** Log in as staff. Open the report: sender, text and photo are visible.
   Move it to In Progress, then Resolved. (Feature 7.)
10. **Close (10 s).** "Eight required features, built with Flutter and Supabase."

## Questions judges may ask (short honest answers)
- **Who can see my location?** Only the contacts I chose, only while sharing is on. The database
  checks this on every read. The app saves map positions on the campus map, not GPS coordinates.
- **Can a student make themselves staff?** No. The role column cannot be changed from the app
  and a database trigger blocks it too. Only the project owner sets it, in the Supabase dashboard.
- **How do you stop reports from leaking who sent them?** A report is split in two tables.
  The public half (category, building, status) is readable by all. The private half (sender,
  text, photo) can be read only by the sender and staff. Row Level Security works on whole rows,
  so splitting the table is what makes this enforceable.
- **What happens if the phone dies while sharing?** The share expires on its own (2 hours at most)
  and a scheduled job clears expired rows.
- **What did AI do?** See `AI_USAGE.md`. Marcus made the design decisions; the AI wrote code under
  his direction and a separate reviewer checked it. Be ready to explain any file yourself.
- **What is not done?** Say plainly whatever still is. Do not claim a feature that was not run.

## Files worth knowing for the explanation
`lib/main.dart` and `lib/app.dart` (start-up and login gate), `lib/data/` (models and the real
Supabase calls), `lib/screens/` (one folder per area), `supabase/migrations/` (tables and security
rules), `supabase/tests/security_tests.sql` (proof the rules hold).
