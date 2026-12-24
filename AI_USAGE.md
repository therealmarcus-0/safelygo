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
