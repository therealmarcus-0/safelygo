# AI USAGE

Record of AI help, for the BPA AI Usage and Documentation Form.

## 2026-12-24

Tool: Claude Code, in the terminal.

**Part 1: planning (no app code)**
- Model: Claude Opus 5.5 (`claude-opus-5-5`).
- What the AI did: read CLAUDE.md and PLAN.md, asked me the seven open design
  questions one at a time with 2-3 options each, then proposed the database
  tables, who can read and write each, and the build order.
- What I (Marcus) did: chose every option and approved the plan.

**Part 2: build steps 1-3 (database, sign-in, reports)**
- Model: Claude Sonnet 5.5 (`claude-sonnet-5-5`) wrote the code and tests.
- Review: a separate reviewer agent, run as the latest Claude Opus through the
  `opus` alias (Claude Code did not show me its exact version number), read the
  work and reported problems. Sonnet then fixed the ones listed in LOG.md.
- What the AI wrote:
  - 5 SQL migration files in `supabase/migrations/` (tables, security rules,
    functions, sample campus data)
  - a local test setup in `supabase/tests/` that runs the SQL on a throwaway
    Postgres and checks the security rules
  - the Flutter app code in `lib/`: login, create account, password reset by
    emailed code, the Reports board, the report form with photo, Settings
  - the tests in `test/`, plus `supabase/SETUP.md` and `.env.example`
- What I (Marcus) did: approved the plan, and chose to let the AI keep working
  through the build order with a stop every 3 steps. The SQL has not yet been run
  on my Supabase project and the app has not yet been tried on a phone; I will
  do both and update this file.
- Also installed (with the AI): the Dart packages `supabase_flutter` and
  `image_picker`, both from my approved plan.

**Part 3: build steps 4-6 (map, emergency directory, trusted contacts and
location sharing)**
- Model: Claude Sonnet 5.5 (`claude-sonnet-5-5`) wrote the code and tests.
- Review: the same kind of separate reviewer agent (latest Claude Opus through
  the `opus` alias; exact version not shown) read the work, found 2 blocking bugs
  and 3 smaller ones (all fixed, see LOG.md).
- What the AI wrote:
  - the campus map drawn in code (`lib/screens/map/`): paths, buildings, report
    pins, Normal/Security modes, building search, contacts' pins, my own pin
  - the emergency directory and call buttons (`lib/screens/security/`)
  - trusted contacts and location sharing: screens, the sharing controller
    (`lib/services/sharing_controller.dart`), the GPS-to-map conversion
    (`lib/data/position_tracker.dart`)
  - a server function for push notifications (`supabase/functions/notify-contacts/`).
    Its logic is tested, but it has never been run against Firebase.
  - more tests (104 in total)
- What I (Marcus) did: told the AI to keep working through the plan with a stop
  every 3 steps. I have not yet run any of this on my phone or my Supabase project.
- Also installed (with the AI): the Dart packages `url_launcher` and
  `geolocator`, both from my approved plan. Firebase packages are NOT added yet.

**Part 4: build step 7 (staff admin panel)**
- Model: Claude Sonnet 5.5 (`claude-sonnet-5-5`) wrote the code and tests
  (`lib/screens/security/staff_board.dart`, `staff_report_detail.dart`, the staff
  repository, and tests). No separate review was run for this small step; the
  database rules it relies on were reviewed earlier.
- What I (Marcus) did: asked the AI to continue through the plan.

**Part 5: visual refresh, preview mode, public repo**
- Model: Claude Sonnet 5.5 (`claude-sonnet-5-5`). It redrew the map in code,
  refreshed the theme, built the dev-only preview and screenshot tools, scanned the
  repo for secrets, rewrote local git history to remove a real school's name from
  CLAUDE.md (my choice), and created the public GitHub repository at my request.
- What I (Marcus) did: said the app looked janky (map, overall look, layout in
  the window), chose to remove the school name from history, and chose a public repo.


## 2026-12-26

Tool: Claude Code, in the terminal.

**Part 6: UI redesign "Night Watch Glass" (frosted and liquid glass, animations, richer map)**
- Models: Claude Opus 5.5 (`claude-opus-5-5`) planned it (Plan Mode), then Claude Sonnet 5.5
  (`claude-sonnet-5-5`) wrote the code and tests. A separate reviewer agent (latest Claude
  Opus through the `opus` alias; exact version not shown) read the whole change and passed it.
- What the AI wrote: the glass kit (`lib/widgets/glass/`), a GPU shader for a "liquid glass"
  lens (`shaders/liquid_refract.frag`, with a fallback to plain frosted glass), restyled
  versions of every screen, a much more detailed map with a second layer of moving scenery,
  rolling-number and animation code, and 15 new tests (125 in total).
- What I (Marcus) did: asked for frosted panels, liquid glass, smooth animations, deeper map
  art and scrolling numbers, and chose: real blur plus the liquid shader, richer code-drawn
  map, the whole app in one pass, and the `flutter_animate` package.
- Also installed (with the AI, asked first): the Dart package `flutter_animate`.
- Not yet run on my phone.


## 2026-12-27

Tool: Claude Code, in the terminal.

**Part 7: checks and documents**
- Model: Claude Sonnet 5.5 (`claude-sonnet-5-5`).
- What the AI did: ran the existing checks (analyze, tests, database security tests, build, node
  tests), compared the app's database calls with the SQL by reading, searched the repo for secrets,
  and wrote `README.md` and `DEMO_SCRIPT.md`. No app code changed.
- What I (Marcus) did: asked it to do everything possible without my input.
