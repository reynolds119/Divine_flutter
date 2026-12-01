# Divine Passport

Divine Passport is a Flutter devotional app for iOS, Android, and web. It connects to the existing Supabase project for
authentication, scripture delivery, saved scriptures, reflections, profile settings, and donations.

## Run locally

Install Flutter dependencies, then run with your Supabase public configuration:

```shell
flutter pub get
flutter run \
  --dart-define=WEB_APP_URL=https://your-site.vercel.app
```

The project's public Supabase URL and publishable key are included in `lib/config.dart`. Never include a Supabase
service-role key or function secret in the client app.

`WEB_APP_URL` and `CHURCH_LIVE_STREAM_URL` are optional. Set `CHURCH_LIVE_STREAM_URL` to the church's HTTPS YouTube
service URL to enable the Home screen's Watch on YouTube action. Set `CHURCH_LIVE_STREAM_IS_ACTIVE=true` only while
the church confirms the service is live; activity is not automatically detected. Without a URL, the app displays an
unavailable state.

See [SETUP.md](SETUP.md) for authentication deep links, payment behavior, and mobile platform notes. Run `flutter test`
and `flutter analyze` before submitting changes.
