/// Public configuration, with the project's public Supabase values as defaults.
///
///   flutter run \
///     --dart-define=WEB_APP_URL=https://your-site.vercel.app
///
/// These are the same two public values the web app used as VITE_SUPABASE_URL and
/// VITE_SUPABASE_PUBLISHABLE_KEY. Never put the service-role key or any function secret here.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://tflsestsqindalsgogvv.supabase.co',
  );
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_9QRpB0Pvw2LbEOd0I8R3Wg_6W1JREuM',
  );

  /// Live website (used to open the administrator portal, which stays a web app).
  static const webAppUrl = String.fromEnvironment('WEB_APP_URL');

  /// Deep link that email confirmation / password-reset links open the app with.
  /// Add it to Supabase > Authentication > URL Configuration > Redirect URLs.
  static const authRedirect = 'io.divinepassport://login-callback/';

  static const defaultCountryCode = '233';

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
