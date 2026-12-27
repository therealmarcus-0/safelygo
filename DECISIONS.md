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

## 2026-12-24: more defaults Claude chose while building steps 4-6 (change any)

| Choice | Why |
|---|---|
| Map is a 4:5 drawing; each report is its own pin in a ring around its building; more than 6 in one building shows a "+N" pin | Matches "pins where reports happened" without piling pins up |
| Normal mode: open reports only. Security mode: also safety spots, resolved reports (faded), glowing busy buildings | Your plan said Security "highlights reports and safety spots" |
| Search finds buildings and safety spots | Blue light phones are things people look for |
| Live mode: the campus drawing stands for 400 m by 500 m; the first GPS fix is pinned to the building you pick | Needed some real-world size; easy to change in `MapProjector` |
| Live mode works only while the app is open | Background location needs a persistent notification and extra permissions; not worth it for the contest |
| Demo mode: tap the map to place your pin, or hold the pin and drag | Plain dragging would also pan the map |
| Sharing needs at least one accepted contact to start | Otherwise "sharing" would feel safe but reach nobody |
| Pins of a removed contact vanish within 30 s | There is no live event for removals |
| Stop asks the server first; if offline it stays ON and shows an error | The screen must never say "off" while contacts can still see you |
| Call buttons only dial 555-01xx, and open the dialer without calling | Hard rule: never a real number |
| Packages added: `url_launcher`, `geolocator` | Both were in the approved plan |

## Needs your decision (in addition to the pending-request question above)

1. **Firebase for push.** I need you to create a free Firebase project and add
   `google-services.json` (steps in `supabase/SETUP.md`, section 6). I will not add
   the Firebase packages until you say go. Also: may I add `google-services.json`
   and service-account files to `.gitignore`? (I did not change it without asking.)
2. **Background location** (pin keeps moving when the app is closed): skip, or
   worth the extra work? Recommended: skip for the contest.


## 2026-12-26: UI redesign "Night Watch Glass" (answers from Marcus)

Marcus asked for a better UI: frosted panels, liquid glass, smooth animations, richer
map art, scrolling numbers. He chose:

| Question | Choice | Why |
|---|---|---|
| How to build the glass | Real blur plus a "liquid" refraction shader | Most impressive look. Riskier: the shader only runs on Flutter's Impeller renderer and cannot be seen on this computer, so every panel falls back to plain frosted glass automatically |
| Map art | Richer, still drawn in code | Keeps map positions unchanged so his own illustration can still go underneath in polish week |
| Where to start | Whole app in one pass | Consistent look sooner |
| Animation package | `flutter_animate` | Short chained animations. This is the only new dependency |

Defaults the AI picked while building (change any):

| Choice | Why |
|---|---|
| All endless motion (moving background colors, swaying trees, glow pulses) stops when the phone's "Remove animations" setting is on | Accessibility; it also lets the tests finish (`pumpAndSettle` never ends if something loops forever) |
| Only a few big things use real blur (nav bar, sheets, headers, a few cards). Long lists use a cheaper "faux glass" with no blur | Many blurs at once can slow down older phones |
| The refraction shader is used on the nav bar, the map's mode pill, the search panel and bottom sheets only | Biggest, most visible panels; keeps cost low |
| The shiny rim and moving glint on glass are drawn with normal Flutter code, not a shader | Works everywhere, shows up in the screenshots, nothing to go wrong |
| The sharing ring is scaled to the smallest timer that fits the time left (15 min, 30 min, 1 hr, 2 hr) | The app does not save when a share started, so it cannot know the exact starting length |
| Each screen brings its own aurora backdrop (`GlassScaffold`), instead of one backdrop under the whole app | Screens slide over each other cleanly; see-through screens would show the old screen through the new one while sliding |
| Scenery on the map (lamps, benches, fountain, car park, dock, flagpole, bushes) has fixed positions in `campus_layout.dart`, checked by a test to stay off buildings and safety spots | Pins and safety-spot markers must never hide behind decoration |
| Added `flutter_test_config.dart` (project root): every test runs with "Remove animations" on, except the ones that test motion | See the first row |
