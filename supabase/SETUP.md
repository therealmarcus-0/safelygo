# Setting up the SafelyGo database (do this once)

Everything here happens in the Supabase dashboard in your browser, plus one
edit to your local `.env`.

## 1. Fix your `.env` (required: the app refuses to start without this)

Your current `.env` has two problems, so open it and change it to match
`.env.example`:

1. `SUPABASE_URL` must be the **API address**, like `https://abcdefghij.supabase.co`.
   It currently holds a dashboard page address. Find it under
   **Project Settings > API** (also shown at the top of the project home page).
2. The key must be the **publishable** key (starts with `sb_publishable_`),
   named `SUPABASE_PUBLISHABLE_KEY`. Your file currently holds a **secret** key
   (`sb_secret_...`) under the name `SUPABASE_ANON_KEY`. Secret keys must never be
   inside an app. Find the publishable key under **Project Settings > API Keys**.

The secret key was never committed to git (I checked the full history), so
nothing leaked that way. Since it has now been sitting in a file with the wrong
name, the safest habit is to **roll (regenerate) the secret key** in the same
API Keys page and delete the old one. It costs nothing, because the app never
needs it.

## 2. Paste the SQL (in order)

Dashboard > **SQL Editor** > New query. For each file in `supabase/migrations/`,
in filename order, open it, copy the whole file, paste, press **Run**:

1. `20261225000100_core.sql`
2. `20261225000200_reports.sql`
3. `20261225000300_trusted_contacts.sql`
4. `20261225000400_location_sharing.sql`
5. `20261225000500_seed_campus.sql`

Each should end with "Success. No rows returned". If one shows an error, stop
and send me the exact message. Do not skip ahead, because later files need the
earlier tables.

Quick check afterwards: **Table Editor** should list `profiles`, `places`,
`emergency_contacts`, `reports`, `report_details`, `trusted_contacts`,
`location_shares`, `device_tokens`, and `contact_request_attempts`, each with
an **RLS enabled** badge, and `places` should have 8 rows.

## 3. Auth settings

Dashboard > **Authentication**:

- **Sign in / Providers > Email**: for development, turn **Confirm email OFF**.
  Then "Create account" logs you in right away. (If you leave it on, the app
  asks for the 6-digit code from the confirmation email, which also works but
  needs email to be delivering.)
- Set **minimum password length** to 8, matching the app.
- **Email Templates > Reset Password**: the app uses a 6-digit code instead of a
  link (links need extra Android setup). Edit the template body so it shows the
  code, for example:

  ```
  <h2>Reset your SafelyGo password</h2>
  <p>Your code is: <b>{{ .Token }}</b></p>
  ```

  If you turned Confirm email on, do the same in the **Confirm signup** template.

Heads up on email delivery: as far as I know, Supabase's built-in email service
only sends to people on your project team and is limited to a few emails per
hour. To demo password reset to judges you will probably need a free custom SMTP
sender (Authentication > SMTP settings). Check the current limits in the
dashboard. We can pick one together before the video.

## 4. Make yourself staff (only you can do this)

Create your account in the app first, then in **SQL Editor** run (put your own
email inside the quotes):

```sql
update public.profiles
set role = 'staff'
where id = (select id from auth.users where email = 'you@example.com');
```

The app can never do this for anyone: the database blocks role changes from the
app, so only the dashboard works.

## 5. Run the app

```
flutter run --dart-define-from-file=.env
```

(Add `-d <device>` to pick a phone. `flutter devices` lists them.)
