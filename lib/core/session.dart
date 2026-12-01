import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_helpers.dart';
import 'auth_service.dart';
import 'models.dart';

final navigatorKey = GlobalKey<NavigatorState>();

/// Holds the signed-in member for the whole app (replaces the per-page `requireAuth()` of the web version).
class Session extends ChangeNotifier {
  Profile? profile;
  bool loading = true;
  Object? loadError;

  /// Set when a confirmation / reset email link failed (expired, already used...). Shown on the login screen.
  String? linkError;

  /// Set when the app was opened by a password-recovery link; the root shows the "new password" screen.
  bool recovering = false;

  StreamSubscription<AuthState>? _sub;

  Future<void> start() async {
    _sub = supabase.auth.onAuthStateChange.listen(
      (state) {
        switch (state.event) {
          case AuthChangeEvent.passwordRecovery:
            recovering = true;
            notifyListeners();
            break;
          case AuthChangeEvent.signedOut:
            profile = null;
            recovering = false;
            notifyListeners();
            break;
          case AuthChangeEvent.signedIn:
            // An email-confirmation link opened the app with a session: pick the account up.
            if (profile == null && !loading && !AuthFlow.active) unawaited(refresh(silent: true));
            break;
          default:
            break;
        }
      },
      onError: (Object error) {
        // supabase-flutter reports a bad/expired deep link through the stream's error channel.
        final d = describeAuthError(error);
        final expired = RegExp(r'expired|invalid', caseSensitive: false).hasMatch('${d.message} ${d.code}');
        linkError = expired
            ? "That email link is invalid or has expired. If you've already confirmed your email, just sign in below. Otherwise request a new confirmation email."
            : d.message;
        notifyListeners();
      },
    );
    await refresh();
  }

  Future<void> refresh({bool silent = false}) async {
    if (!silent) {
      loading = true;
      loadError = null;
      notifyListeners();
    }
    try {
      final result = await loadApprovedProfile();
      profile = result.profile;
    } catch (error) {
      loadError = error;
      profile = null;
    }
    loading = false;
    // Signed in by an email link: close any login / sign-up screens still open above the root.
    if (profile != null) navigatorKey.currentState?.popUntil((r) => r.isFirst);
    notifyListeners();
  }

  void signedIn(Profile p) {
    profile = p;
    linkError = null;
    loading = false;
    notifyListeners();
  }

  void updateProfile(Profile p) {
    profile = p;
    notifyListeners();
  }

  void clearLinkError() {
    linkError = null;
    notifyListeners();
  }

  void finishRecovery() {
    recovering = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    await logout();
    profile = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({super.key, required Session session, required super.child}) : super(notifier: session);

  static Session of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}
