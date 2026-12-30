# Deepu Kitchen

A food ordering app for Deepu Kitchen, a home kitchen, and the admin CRM that runs it.

| Folder | What it is |
| --- | --- |
| `app/` | Customer Android app, in Flutter |
| `crm/` | Admin CRM website, in React |
| `supabase/` | Database tables, access rules and their tests |

## Set up the live services

### 1. Supabase (database and login)

1. Create a project at [supabase.com](https://supabase.com). Choose the Mumbai region.
2. In **SQL Editor**, run each file in `supabase/migrations/` in name order, once.
3. In **Authentication > Users**, add yourself with an email and a strong password.
4. In **SQL Editor**, make that user the admin:

   ```sql
   insert into public.admin_users (user_id)
   select id from auth.users where email = 'you@example.com';
   ```

5. In **Project Settings > API keys**, copy the project URL and the *publishable* key. Never copy the secret key into this repository, GitHub variables or Cloudflare.

### 2. Cloudflare Pages (CRM hosting)

Create a Pages project from this repository with these settings:

- Root directory: `crm`
- Build command: `npm run build`
- Output directory: `dist`
- Environment variables: `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`

The Node version (`crm/.node-version`), the security headers (`crm/public/_headers`) and the
single-page routing (`crm/public/_redirects`) are already in the repository, so Cloudflare needs
no extra settings. It rebuilds and redeploys on every push to `main`.

On first sign-in the CRM asks you to connect an authenticator app.

### 3. GitHub (APK builds)

In **Settings > Secrets and variables > Actions**, add these *variables*: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `GOOGLE_WEB_CLIENT_ID`.

Create one signing key and keep a private copy of it. Android accepts an update only if it is signed with the same key.

```sh
keytool -genkeypair -v -keystore release.jks -alias release -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 release.jks
```

Add these *secrets*: `ANDROID_KEYSTORE_BASE64` (the second command's output), `ANDROID_KEYSTORE_PASSWORD`, and `ANDROID_KEY_ALIAS` (`release`).

### 4. Google sign-in

In [Google Cloud Console](https://console.cloud.google.com), create two OAuth clients in one project:

- **Web application**: put its client ID in the GitHub variable `GOOGLE_WEB_CLIENT_ID`, and its ID and secret in Supabase under **Authentication > Sign In / Providers > Google**.
- **Android**: package name `com.homekitchen.orders`, with the SHA-1 shown by `keytool -list -v -keystore release.jks`.

## Get the APK

Every pull request and every change to `main` builds it. Open the run under **Actions**, download `home-kitchen-apk`, and install the `arm64-v8a` file, which suits almost all current phones.

Builds made before the services above are set still install, and say they are a test version.

## Work on the code

```sh
supabase/tests/run.sh          # needs a local Postgres and a superuser role

cd crm && npm ci
cp .env.example .env.local     # then fill it in
npm run dev
npm test

cd app && flutter pub get
flutter test
flutter run --dart-define SUPABASE_URL=... --dart-define SUPABASE_PUBLISHABLE_KEY=...
```
