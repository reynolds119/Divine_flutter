// Pure helpers for authentication (port of js/auth-helpers.js). No Flutter or Supabase imports,
// so they are unit-tested with `flutter test`.

final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

bool isEmail(String? value) => _emailPattern.hasMatch((value ?? '').trim());

/// Turns the many ways people type a phone number into E.164 (+233241234567), or null if it can't be valid.
String? normalizePhone(String? input, [String defaultCountryCode = '233']) {
  var value = (input ?? '').trim().replaceAll(RegExp(r'[\s().-]'), '');
  if (value.isEmpty) return null;
  if (value.startsWith('00')) value = '+${value.substring(2)}';
  final e164 = RegExp(r'^\+[1-9]\d{7,14}$');
  if (value.startsWith('+')) return e164.hasMatch(value) ? value : null;
  if (!RegExp(r'^\d+$').hasMatch(value)) return null;
  final digits = defaultCountryCode.replaceAll(RegExp(r'\D'), '');
  final country = digits.isEmpty ? '233' : digits;
  if (value.startsWith('0')) {
    value = '+$country${value.substring(1)}';
  } else if (RegExp(r'^[1-9]\d{10,14}$').hasMatch(value)) {
    value = '+$value';
  }
  return e164.hasMatch(value) ? value : null;
}

bool validPassword(String? password) =>
    password != null &&
    password.length >= 8 &&
    RegExp(r'[A-Z]').hasMatch(password) &&
    RegExp(r'[0-9]').hasMatch(password);

class PasswordStrength {
  final int score;
  final String label;
  const PasswordStrength(this.score, this.label);
}

/// 0 (empty) - 4 (strong). validPassword() is still the rule that gates sign-up.
PasswordStrength passwordStrength(String? password) {
  final value = password ?? '';
  if (value.isEmpty) return const PasswordStrength(0, '');
  var score = 0;
  if (value.length >= 8) score++;
  if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[a-z]').hasMatch(value)) score++;
  if (RegExp(r'[0-9]').hasMatch(value)) score++;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(value) || value.length >= 14) score++;
  if (!validPassword(value) && score > 2) score = 2;
  const labels = ['', 'Weak', 'Fair', 'Good', 'Strong'];
  return PasswordStrength(score, labels[score]);
}

/// An Exception that carries a stable [code] and the next step the UI should offer ([action]):
/// "resend" (confirmation email), "reset" (password reset), "signin", "relogin" (stale session).
class AppAuthError implements Exception {
  final String message;
  final String code;
  final String? action;
  final Object? cause;
  AppAuthError(this.message, {this.code = 'unknown', this.action, this.cause});

  @override
  String toString() => message;
}

class AuthMessage {
  final String message;
  final String code;
  final String? action;
  const AuthMessage(this.message, this.code, [this.action]);
}

const _smtpHint =
    "The email service isn't set up correctly yet. An administrator needs to configure SMTP in Supabase (see README, “Fix: emails not arriving”).";

/// Reads a property that may or may not exist on a Supabase exception type (they differ between versions).
Object? _prop(Object? error, String name) {
  if (error == null) return null;
  try {
    final d = error as dynamic;
    switch (name) {
      case 'code':
        return d.code;
      case 'errorCode':
        return d.errorCode;
      case 'statusCode':
        return d.statusCode;
      case 'status':
        return d.status;
      case 'message':
        return d.message;
    }
  } catch (_) {}
  return null;
}

/// Converts a Supabase/GoTrue/PostgREST/network error into something a member can act on.
AuthMessage describeAuthError(Object? error) {
  if (error is AppAuthError) return AuthMessage(error.message, error.code, error.action);

  final msg = _prop(error, 'message');
  final raw = (msg ?? error ?? '').toString();
  final code = ((_prop(error, 'code') ?? _prop(error, 'errorCode') ?? '')).toString().toLowerCase();
  final status = int.tryParse((_prop(error, 'statusCode') ?? _prop(error, 'status') ?? '0').toString()) ?? 0;
  final text = raw.toLowerCase();
  final typeName = error.runtimeType.toString();

  AuthMessage out(String message, [String? c, String? action]) =>
      AuthMessage(message, c ?? (code.isEmpty ? 'unknown' : code), action);

  if (typeName.contains('AuthRetryableFetch') ||
      typeName.contains('SocketException') ||
      typeName.contains('ClientException') ||
      typeName.contains('TimeoutException') ||
      RegExp(r'failed to fetch|networkerror|load failed|network request failed|socketexception|failed host lookup|connection (refused|closed|reset)')
          .hasMatch(text)) {
    return out("We can't reach the server. Check your internet connection and try again.", 'network');
  }
  if (code == 'email_not_confirmed' || text.contains('email not confirmed')) {
    return out(
        "Your email address isn't confirmed yet. Open the confirmation email we sent (check spam too), or send a new one.",
        'email_not_confirmed',
        'resend');
  }
  if (code == 'phone_not_confirmed' || text.contains('phone not confirmed')) {
    return out("Your phone number isn't verified yet. Sign up again to receive a new code.", 'phone_not_confirmed');
  }
  if (code == 'invalid_credentials' || text.contains('invalid login credentials')) {
    return out(
        "That email/phone and password don't match. Check for typos, or use “Forgot password?” if you were invited or can't remember it.",
        'invalid_credentials',
        'reset');
  }
  if (code == 'user_not_found' ||
      RegExp(r'user from sub claim in jwt does not exist|user not found').hasMatch(text)) {
    return out('Your saved sign-in is no longer valid. Please sign in again.', 'user_not_found', 'relogin');
  }
  if (code == 'email_exists' ||
      code == 'user_already_exists' ||
      RegExp(r'already (been )?registered|already exists').hasMatch(text)) {
    return out('An account with this email already exists. Sign in instead, or reset your password.', 'email_exists',
        'signin');
  }
  if (code == 'phone_exists') {
    return out('An account with this phone number already exists. Try signing in.', code, 'signin');
  }
  if (code == 'over_email_send_rate_limit' || text.contains('email rate limit')) {
    return out("We've sent too many emails in a short time. Please wait a few minutes and try again.",
        'over_email_send_rate_limit');
  }
  if (code == 'over_sms_send_rate_limit') {
    return out('Too many SMS codes requested. Please wait a few minutes.', code);
  }
  if (code == 'over_request_rate_limit' || status == 429 || RegExp(r'too many requests|rate limit').hasMatch(text)) {
    return out('Too many attempts. Please wait a minute and try again.', 'over_request_rate_limit');
  }
  if (code == 'email_address_not_authorized' || (text.contains('not authorized') && text.contains('email'))) {
    return out(
        "We can't send email to this address yet because the project is still using Supabase's test email service. An administrator needs to set up custom SMTP (see README).",
        'email_address_not_authorized');
  }
  if (code == 'email_address_invalid' || RegExp(r'email address .* is invalid').hasMatch(text)) {
    return out("That email address isn't accepted. Check it and try again.", 'email_address_invalid');
  }
  if (code == 'weak_password' || RegExp(r'password should be at least|weak password').hasMatch(text)) {
    return out('Choose a stronger password: 8+ characters with a capital letter and a number.', 'weak_password');
  }
  if (code == 'same_password' || text.contains('different from the old password')) {
    return out('Your new password must be different from your current one.', 'same_password');
  }
  if (code == 'otp_expired' ||
      RegExp(r'token has expired or is invalid|otp.*expired|link is invalid or has expired|invalid or expired')
          .hasMatch(text)) {
    return out('That code or link is invalid or has expired. Request a new one.', 'otp_expired', 'resend');
  }
  if (code == 'signup_disabled' || RegExp(r'signups not allowed|signup is disabled|signups are disabled').hasMatch(text)) {
    return out('New sign-ups are currently turned off. Please contact the administrator.', 'signup_disabled');
  }
  if (code == 'sms_send_failed' ||
      code == 'phone_provider_disabled' ||
      RegExp(r'unable to get sms provider|sms provider').hasMatch(text)) {
    return out("We couldn't send the SMS code. Sign up with your email address instead, or contact the administrator.",
        code.isEmpty ? 'sms_send_failed' : code);
  }
  if (code == 'captcha_failed') return out('Captcha check failed. Please try again.', code);
  if (code == 'user_banned') return out('This account has been disabled. Please contact the administrator.', code);
  if (RegExp(r'error sending (confirmation|recovery|invite|magic ?link|email|sign ?up)|sending .* email').hasMatch(text) ||
      code == 'hook_timeout' ||
      code == 'hook_timeout_after_retry') {
    return out(_smtpHint, 'email_send_failed');
  }
  if (code == 'session_not_found' ||
      code == 'bad_jwt' ||
      RegExp(r'auth session missing|invalid jwt|jwt expired|refresh token').hasMatch(text)) {
    return out('Your session has ended. Please sign in again.', code.isEmpty ? 'session_missing' : code, 'relogin');
  }
  if (code == 'pgrst202' || text.contains('could not find the function')) {
    return out(
        'The database is missing a recent update. An administrator must run sql/setup_project.sql in the Supabase SQL Editor.',
        'db_outdated');
  }
  return out(raw.isEmpty ? 'Something went wrong. Please try again.' : raw, code.isEmpty ? 'unknown' : code);
}

/// True for errors that mean "the saved session refers to nothing real any more".
bool isStaleSessionError(Object? error) {
  final code = ((_prop(error, 'code') ?? _prop(error, 'errorCode') ?? '')).toString().toLowerCase();
  final text = (_prop(error, 'message') ?? error ?? '').toString().toLowerCase();
  const codes = [
    'user_not_found',
    'session_not_found',
    'bad_jwt',
    'refresh_token_not_found',
    'refresh_token_already_used',
    'user_banned',
  ];
  return codes.contains(code) ||
      RegExp(r'user from sub claim in jwt does not exist|invalid jwt|jwt expired|invalid refresh token|refresh token not found|session.*not.*found')
          .hasMatch(text);
}

/// GoTrue hides whether an email is already registered: for an address that already has a confirmed account,
/// signUp "succeeds" but returns a user with an empty identities list and sends no email at all.
bool isAlreadyRegistered(List<dynamic>? identities, {required bool hasUser}) =>
    hasUser && identities != null && identities.isEmpty;

/// Strips everything but digits; used for the one-time code box.
String cleanOtp(String? value) {
  final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
  return digits.length > 10 ? digits.substring(0, 10) : digits;
}

bool isPlausibleOtp(String? value) => RegExp(r'^\d{6,10}$').hasMatch(cleanOtp(value));

const _commonEmailDomains = [
  'gmail.com',
  'yahoo.com',
  'outlook.com',
  'hotmail.com',
  'icloud.com',
  'live.com',
  'yahoo.co.uk',
  'googlemail.com',
  'proton.me',
  'protonmail.com',
];

int _editDistance(String a, String b) {
  final rows = List.generate(a.length + 1, (i) => [i, ...List.filled(b.length, 0)]);
  for (var j = 1; j <= b.length; j++) {
    rows[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      rows[i][j] = [rows[i - 1][j] + 1, rows[i][j - 1] + 1, rows[i - 1][j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
  }
  return rows[a.length][b.length];
}

/// "ama@gmial.com" -> "ama@gmail.com". A mistyped domain is the most common reason a confirmation email never arrives.
String? suggestEmailFix(String? email) {
  final value = (email ?? '').trim().toLowerCase();
  final at = value.lastIndexOf('@');
  if (at < 1) return null;
  final domain = value.substring(at + 1);
  if (domain.isEmpty || _commonEmailDomains.contains(domain)) return null;
  String? best;
  var bestDistance = 99;
  for (final candidate in _commonEmailDomains) {
    final d = _editDistance(domain, candidate);
    if (d > 0 && d <= 2 && d < bestDistance) {
      best = candidate;
      bestDistance = d;
    }
  }
  return best == null ? null : '${value.substring(0, at)}@$best';
}
