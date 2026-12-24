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

## 6. Push notifications (build step 6c): needs you

The app already shares locations and the contacts see them. The last piece is the
phone notification "Alice started sharing their location". It needs a free
Firebase project, which only you can create:

1. Go to the Firebase console, **Add project** (no billing card needed for
   Cloud Messaging; turn Google Analytics off to keep it simple).
2. **Add app > Android**. Package name: the `applicationId` in
   `android/app/build.gradle.kts` (tell me if you cannot find it).
3. Download `google-services.json` and put it in `android/app/`.
   **Do not commit it** (ask me to add it to `.gitignore`).
4. **Project settings > Service accounts > Generate new private key.** This
   downloads a JSON file. It is a secret: never commit it, never put it in the
   app. It only goes into a Supabase secret (next step).
5. Tell me when 1 to 3 are done and I will add the Firebase packages
   (`firebase_core`, `firebase_messaging`) and the app code. I will ask before
   adding them.

Server side (can be done now; needs the Supabase CLI, or the dashboard's
Edge Functions editor): the function lives in
`supabase/functions/notify-contacts/`.

- Secrets to set (dashboard > Edge Functions > Secrets):
  `FIREBASE_SERVICE_ACCOUNT` (the whole JSON from step 4) and `WEBHOOK_SECRET`
  (any long random text you make up).
- Deploy the function, then create a **Database Webhook**: Database > Webhooks >
  new, table `location_shares`, event **Insert** only, type "Supabase Edge
  Function", function `notify-contacts`, and an HTTP header
  `x-webhook-secret` with the same value as `WEBHOOK_SECRET`.

The function's logic is tested (`node --test supabase/functions/notify-contacts/logic.test.ts`),
but the part that talks to Firebase has **never been run**. We will test it
together once the Firebase project exists.

## 7. What to tap to test everything built so far

You need two accounts to test sharing. Easiest: create a second account on a
second phone or the Android emulator (or log out and use another email).
Call them **A** (you) and **B**.

1. **Sign up / in.** Open the app > Create account > name, email, password (8+).
   You land on the Map tab. Log out (Settings > Log out), log back in.
2. **Report.** Reports tab > Submit a report > pick category + building, type a
   description, optionally add a photo > Send report. You see "Report sent" and a
   card in the **New** column. On the Map tab a red pin appears at that building.
3. **Privacy.** Log in as B: B sees the same card (category, building, status) but
   nothing about who sent it. (Staff will see more in step 7.)
4. **Map.** Tap the pin: category + status. Tap a building: its name and open
   reports. Search bar at the bottom > type "lib" > tap Library: it zooms and
   rings it. Right side: tap **Security**: blue light phones and the safety office
   appear, resolved reports show faded.
5. **Emergency directory.** Security tab: tap the red button: your phone's
   dialer opens with 555-0100 typed in (do not press call, it is a fake number).
6. **Trusted contact.** As A, Security tab > "Their student email" = B's email >
   Add. You see the same neutral message for any email. Log in as B: Security tab
   > "Requests for you" shows A > Accept.
7. **Sharing (Demo).** As A: Location sharing > Demo > pick your building > 15 min >
   Start sharing. It says ON with a countdown. Map tab: tap elsewhere, your pin
   moves. Hold the pin and drag it. As B, the Map tab shows A's pin labelled
   "(DEMO)".
8. **Stop / expire / log out.** A taps Stop sharing: B's pin disappears. Start
   again and log A out: B's pin disappears too.
9. **Live mode** (real phone only): choose Live > start. Allow location when
   asked. Walk about 20 m: the pin moves a little on the map. Deny the permission
   instead: sharing does NOT start and you get a message.

Anything that looks wrong: tell me exactly what you tapped and what you saw.

### Step 7 checks (staff panel)
10. Make your own account staff (section 4). Log out and back in. Security tab now
    shows **New / In Progress / Resolved** tabs. Open a report: you see who sent it,
    what they wrote, the photo, and a status switch. Tap **In Progress**; the report
    moves tabs and its map pin keeps updating. Log in as a student: they see the
    normal Security screen, never this one.

