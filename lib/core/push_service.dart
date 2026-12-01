/// Scripture alerts.
///
/// The web app used Web Push (VAPID keys + a service worker + the `push_subscriptions` table with
/// endpoint/p256dh/auth columns). A phone app can't use that: it needs Firebase Cloud Messaging (Android)
/// and APNs (iOS). That is a back-end change as well (a new token table and a sender in
/// supabase/functions/send-scriptures), so it is deliberately NOT faked here.
///
/// See SETUP.md ("Push notifications") for the exact steps. Once FCM is wired in, implement [enable] to:
///   1. request notification permission,
///   2. read the FCM token (`FirebaseMessaging.instance.getToken()`),
///   3. upsert it into a `device_tokens` table keyed by user_id.
class PushService {
  static Future<void> enable(String userId) async {
    throw Exception(
        'Push alerts are not set up in the app yet. Your scripture is still delivered by email or SMS as chosen above. An administrator can enable app notifications (see SETUP.md).');
  }
}
