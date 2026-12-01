# Divine Passport — Flutter app

A Flutter (Dart) port of the **member-facing** Divine Passport web app. It talks to the **same Supabase project**
(Auth, Postgres, Storage, Edge Functions), so no database or function changes are needed to run it.

## What was converted

| Web (Vite PWA) | Flutter |
|---|---|
| `index.html` splash | `lib/screens/landing_screen.dart` |
| `login.html`, `js/auth.js` | `login_screen.dart`, `core/auth_service.dart` |
| `register.html` (+ email/SMS code step) | `register_screen.dart` |
| `reset-password.html` | `reset_password_screen.dart` |
| `home.html`, `js/scripture.js` | `home_screen.dart` (claim, save, feedback, chime, 5-min refresh on resume) |
| `saved.html`, `js/saved.js` | `saved_screen.dart` |
| `give.html`, `js/give.js` | `give_screen.dart` (Paystack + international bank transfer) |
| `profile.html`, `js/profile.js` | `profile_screen.dart` |
| `js/auth-helpers.js` (+ its tests) | `core/auth_helpers.dart`, `test/auth_helpers_test.dart` |
| `js/sound.js` chime | `core/chime.dart` (same 4-note chime, rendered to WAV in memory) |
| `css/style.css` tokens, light/dark | `theme.dart` (native navy-and-gold theme) |
| `requireAuth()` redirects | `core/session.dart` + `_Root` in `main.dart` |

**Not converted**

* **Admin portal** (`/admin`) stays a web app. Admin accounts see a screen with a button that opens it.
* **Push alerts**: Web Push (VAPID + service worker) has no mobile equivalent. The button is present but explains it isn't set up; see "Push notifications" below.
* Supabase Edge Functions, SQL, email templates, setup scripts: unchanged and still used.

## 1. Install dependencies

Android and iOS Flutter runners are included. Install the Dart packages and run the existing tests:

```bash
cd divine_passport
flutter pub get
flutter test
```

## 2. Run it

```bash
flutter run \
  --dart-define=WEB_APP_URL=https://your-site.vercel.app \
  --dart-define=CHURCH_LIVE_STREAM_URL=https://www.youtube.com/watch?v=YOUR_VIDEO_ID
```

The project's public Supabase URL and publishable key are configured in `lib/config.dart`; they are included in
the app and do not require environment variables. You can override them with `--dart-define=SUPABASE_URL=...` and
`--dart-define=SUPABASE_PUBLISHABLE_KEY=...` when needed. These are public client values; never put the service-role
key or any `.env.functions` secret in the app.
`WEB_APP_URL` and `CHURCH_LIVE_STREAM_URL` are optional. Without a livestream URL, the Home screen shows an upcoming
link state and does not claim the service is currently live. Set `CHURCH_LIVE_STREAM_IS_ACTIVE=true` only when the
church confirms the configured stream is live; stream activity is not automatically detected.

The church mark in `assets/images/app_icon.png` is used for Android, iOS, and web icons. After changing it, regenerate
the platform icons with `dart run flutter_launcher_icons`.

## 3. Email links (confirm sign-up, reset password)

1. Supabase Dashboard → Authentication → URL Configuration → **Redirect URLs** → add  
   `io.divinepassport://login-callback/`  
   (`npm run setup:email` keeps existing redirect URLs, so adding this by hand is safe.)
2. The existing email templates use `{{ .ConfirmationURL }}`, so they work unchanged: after Supabase verifies the
   token it redirects to the deep link and the app signs the member in.
The Android intent filter and iOS URL scheme are already configured in the platform projects. The Android app also
declares internet access and HTTPS URL visibility for external checkout and livestream links. The 6-digit code on the
sign-up screen works even if the link never opens the app.

## 4. Giving (Paystack)

The `initialize-donation` function sets Paystack's `callback_url` to your **website's** `give.html`, so after paying, the
browser lands on the web page, which also confirms the donation. In the app, returning to it triggers
`verify-donation` automatically using the reference saved when checkout started, and **Check again** is available.
No function change is needed.

## 5. Push notifications (not done)

Add Firebase Cloud Messaging (and APNs for iOS), then:

1. `flutter pub add firebase_core firebase_messaging` and run `flutterfire configure`.
2. Add a table, e.g. `device_tokens(user_id uuid, token text unique, platform text)` with RLS like `push_subscriptions`.
3. Implement `PushService.enable` in `lib/core/push_service.dart` (permission → token → upsert).
4. Extend `supabase/functions/send-scriptures` to also send to those tokens via FCM HTTP v1.

## Notes

* iOS builds require macOS and Xcode. Android builds require the Android SDK.
* Push notifications are not yet backed by a mobile push provider; the Profile action reports setup errors rather than
  pretending notifications are enabled.
