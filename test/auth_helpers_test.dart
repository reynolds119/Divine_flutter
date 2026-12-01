import 'package:divine_passport/core/auth_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

class _Err {
  final String? code;
  final String? message;
  final int? status;
  _Err({this.code, this.message, this.status});
}

void main() {
  test('normalizePhone accepts the formats people actually type', () {
    expect(normalizePhone('0241234567'), '+233241234567');
    expect(normalizePhone('024 123 4567'), '+233241234567');
    expect(normalizePhone('+233 24 123 4567'), '+233241234567');
    expect(normalizePhone('233241234567'), '+233241234567');
    expect(normalizePhone('00233241234567'), '+233241234567');
    expect(normalizePhone('(+44) 7700 900123'), '+447700900123');
    expect(normalizePhone('0241234567', '234'), '+234241234567');
  });

  test('normalizePhone rejects junk', () {
    expect(normalizePhone(''), isNull);
    expect(normalizePhone('abc'), isNull);
    expect(normalizePhone('+0123456789'), isNull);
    expect(normalizePhone('12345'), isNull);
  });

  test('password rules', () {
    expect(validPassword('Abcdefg1'), isTrue);
    expect(validPassword('abcdefg1'), isFalse);
    expect(validPassword('ABCDEFGH'), isFalse);
    expect(validPassword('Ab1'), isFalse);
    expect(passwordStrength('').score, 0);
    expect(passwordStrength('abc').score <= 2, isTrue);
    expect(passwordStrength('Correct-Horse-Battery9').score, 4);
  });

  test('duplicate sign-up is detected from the empty identities list', () {
    expect(isAlreadyRegistered([], hasUser: true), isTrue);
    expect(isAlreadyRegistered(['x'], hasUser: true), isFalse);
    expect(isAlreadyRegistered(null, hasUser: false), isFalse);
    expect(isAlreadyRegistered([], hasUser: false), isFalse);
  });

  test('errors become actionable messages', () {
    expect(describeAuthError(_Err(code: 'invalid_credentials', message: 'Invalid login credentials')).action, 'reset');
    expect(describeAuthError(_Err(message: 'Invalid login credentials')).code, 'invalid_credentials');
    final unconfirmed = describeAuthError(_Err(code: 'email_not_confirmed', message: 'Email not confirmed'));
    expect(unconfirmed.action, 'resend');
    expect(unconfirmed.message, contains("isn't confirmed"));
    expect(describeAuthError(_Err(code: 'over_email_send_rate_limit', status: 429)).code, 'over_email_send_rate_limit');
    expect(describeAuthError(_Err(status: 429, message: 'x')).code, 'over_request_rate_limit');
    expect(describeAuthError(_Err(code: 'email_address_not_authorized')).message, contains('SMTP'));
    expect(describeAuthError(_Err(code: 'unexpected_failure', message: 'Error sending confirmation email')).code,
        'email_send_failed');
    expect(describeAuthError(_Err(message: 'Failed to fetch')).code, 'network');
    final stale = describeAuthError(_Err(code: 'user_not_found', message: 'User from sub claim in JWT does not exist'));
    expect(stale.action, 'relogin');
    expect(describeAuthError(_Err(code: 'otp_expired', message: 'Token has expired or is invalid')).action, 'resend');
    expect(describeAuthError(_Err(code: 'PGRST202', message: 'Could not find the function public.ensure_my_profile')).code,
        'db_outdated');
    expect(describeAuthError(Exception('boom')).message, contains('boom'));
  });

  test('stale session detection', () {
    expect(isStaleSessionError(_Err(code: 'user_not_found')), isTrue);
    expect(isStaleSessionError(_Err(message: 'User from sub claim in JWT does not exist')), isTrue);
    expect(isStaleSessionError(_Err(message: 'Invalid Refresh Token: Refresh Token Not Found')), isTrue);
    expect(isStaleSessionError(_Err(code: 'over_request_rate_limit')), isFalse);
    expect(isStaleSessionError(_Err(message: 'Failed to fetch')), isFalse);
  });

  test('one-time codes and emails', () {
    expect(cleanOtp(' 123 456 '), '123456');
    expect(isPlausibleOtp('12345'), isFalse);
    expect(isPlausibleOtp('123456'), isTrue);
    expect(isEmail('a@b.co'), isTrue);
    expect(isEmail('a@b'), isFalse);
  });

  test('mistyped email domains get a suggestion', () {
    expect(suggestEmailFix('ama@gmial.com'), 'ama@gmail.com');
    expect(suggestEmailFix('kofi@yaho.com'), 'kofi@yahoo.com');
    expect(suggestEmailFix('kofi@hotmial.com'), 'kofi@hotmail.com');
    expect(suggestEmailFix('ama@gmail.com'), isNull);
    expect(suggestEmailFix('ama@gctu.edu.gh'), isNull);
    expect(suggestEmailFix('not-an-email'), isNull);
  });
}
