# Turning on accounts (sign-in and saved progress)

The site already contains the sign-in code. It stays hidden until you give it a Supabase project. Supabase is a hosted database with sign-in built in; the free plan is enough to start.

## What you do (about 20 minutes, once)

1. **Make the project.** Go to supabase.com, sign in, choose New project, pick a name and a region near your learners, and save the database password somewhere safe.
2. **Copy two values** from Project Settings, then API: the **Project URL** and the **anon public key**. Both are meant to be public. Never share the `service_role` key with anyone, including me.
3. **Create the tables.** Open SQL Editor, choose New query, paste the whole of `supabase/setup.sql` from this repository, and press Run. It turns on row-level security, so each person can only reach their own rows.
4. **Allow the site address.** Authentication, then URL Configuration. Site URL: `https://grammar-daily.github.io/`. Under Redirect URLs add `https://grammar-daily.github.io/app.html`. When you buy a domain, add its two addresses here as well.
5. **Make the email show a code.** Authentication, then Emails (Templates). In both the "Confirm sign up" and "Magic Link" templates, make sure the message contains `{{ .Token }}`, for example: `Your Grammar Daily sign-in code is {{ .Token }}`. The app asks people to type this code, which works inside an installed iPhone app, where email links often do not.
6. **Real email sending.** Supabase's built-in email service allows only a few emails an hour. Before you invite people, set up your own sender under Authentication, then SMTP Settings (Resend, Postmark or Brevo all have free plans).
7. **Google sign-in (optional).** In Google Cloud Console, create a project, set up the OAuth consent screen (app name, your support email, links to the Privacy and Terms pages), then Credentials, Create OAuth client ID, type Web application. Add the authorised redirect URI shown in Supabase under Authentication, Providers, Google (it ends in `/auth/v1/callback`). Paste the client ID and secret into that Supabase page and switch Google on. Without this step, the Google button will not work, so set `"google": false` in `account-config.json` until it is done.
8. **Send me** the Project URL and the anon public key. I put them into `scripts/account-config.json`, rebuild and push. The Sign in button then appears on the site, and the Privacy, Terms and storage pages change to describe accounts.

## Safety settings worth turning on

- Authentication, Attack Protection: turn on CAPTCHA (Cloudflare Turnstile is free) once real people use it.
- Authentication, Sign In / Providers, Email: keep "Email OTP expiration" short (the default of one hour is fine) and the code length at 6.
- Authentication, Sessions: leave refresh token rotation on (it is by default).
- Authentication, Rate Limits: leave Supabase's limits on sign-in and email codes at their defaults, or lower them. The app also asks people to wait a minute between code emails and stops after five wrong codes, but only Supabase's own limits stop someone who is not using the app.
- Authentication, URL Configuration: keep the Redirect URLs list to your own addresses only. A sign-in can only come back to a listed address.
- Project Settings, API: never put the `service_role` key in the site, in this repository, or in a message. The site only ever needs the anon key.
- Do not turn off row-level security on any table. The SQL leaves it on and the app depends on it.

## How it keeps people separate

- Each person's progress is one row, tied to their account id. Row-level security means the database itself refuses to show or change any other row, even if someone edits the app in their browser.
- The app also remembers on the device which account the saved progress belongs to. If someone else signs in on the same device, the earlier person's progress is not mixed into theirs, and signing out removes the progress from that device (it stays in the account).
- Premium on an account is stored in a table that people can read but not write. Only the `redeem_code` function can switch it on. It allows ten wrong guesses an hour (even when many guesses arrive at the same moment), and a code works for one account only.
- This was tested against a real PostgreSQL database with the same row rules: another person's progress could not be read, changed, deleted or replaced, Premium could not be switched on by hand, and the secret tables could not be read.
- Premium lessons are still delivered to every browser, because the lesson file is public. The code and account only switch Premium on in the app. That is fine for a free early version. Before taking payments, the Premium lessons should move into a table that only paying accounts can read (ask me and I will build it).

## Visit counter (optional, only after a visitor taps Accept)

The cookie banner asks visitors whether their visits may be counted. Only after Accept, the page sets a first-party cookie `gd_vid` (a random 24-character id, up to 180 days) and sends one short record per page view to the `visits` table: id, time, page, coarse app section (for example `home`, `cards`, never a lesson id), `web` or `installed`, and the browser language. Decline, or a Global Privacy Control signal, sends and stores nothing.

* The SQL is the last section of `supabase/setup.sql` (also kept as `supabase-visits.sql`). It is safe to run again.
* Nobody can read the table through the website or the API. You read it in the Supabase dashboard: Table Editor > `visits`, or run `select * from public.visits_daily;` (views, visitors, installs per day) and `select * from public.visits_pages;` (last 30 days by page) in the SQL Editor.
* Guards: at most 300 records a minute for the whole site and 120 an hour per visitor; records older than 400 days are deleted now and then.
* A visitor who turns counting off in the app (Backup & install > Privacy choices) has the cookie removed and their records deleted.
