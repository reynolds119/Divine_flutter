import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'auth_helpers.dart';
import 'models.dart';

SupabaseClient get supabase => Supabase.instance.client;

const _profileFields =
    'user_id,email,full_name,phone,delivery_channel,nationality,occupation,profile_photo,role,registration_status,created_at';
const _avatarTypes = {'image/jpeg', 'image/png', 'image/webp'};
const _avatarMaxBytes = 750 * 1024;
const _pendingAvatarKey = 'dp.pendingAvatar';
const lastIdentityKey = 'dp.lastIdentity';

/// Wraps any Supabase/network error as an [AppAuthError] with a friendly message plus `.code` and `.action`.
AppAuthError toAppError(Object error) {
  if (error is AppAuthError) return error;
  final d = describeAuthError(error);
  return AppAuthError(d.message, code: d.code, action: d.action, cause: error);
}

/// A photo chosen by the member, already read into memory and validated.
class Avatar {
  final Uint8List bytes;
  final String contentType;
  const Avatar(this.bytes, this.contentType);
  String get extension => contentType.split('/')[1].replaceAll('jpeg', 'jpg');
}

String? _typeFromName(String name) {
  final n = name.toLowerCase();
  if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
  if (n.endsWith('.png')) return 'image/png';
  if (n.endsWith('.webp')) return 'image/webp';
  return null;
}

/// Opens the gallery and validates the pick (JPEG/PNG/WebP, under 750 KB). Returns null if cancelled.
Future<Avatar?> pickAvatar() async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 900, maxHeight: 900, imageQuality: 85);
  if (file == null) return null;
  final type = _typeFromName(file.name) ?? _typeFromName(file.path) ?? file.mimeType;
  final bytes = await file.readAsBytes();
  if (type == null || !_avatarTypes.contains(type) || bytes.length > _avatarMaxBytes) {
    throw AppAuthError('Choose a JPEG, PNG, or WebP image smaller than 750 KB.');
  }
  return Avatar(bytes, type);
}

/* ---------- profile photo ---------- */

Future<String> updateProfilePhoto(Avatar photo) async {
  final user = supabase.auth.currentSession?.user;
  if (user == null) throw AppAuthError('Please sign in before changing your photo.');
  final path = '${user.id}/profile-${DateTime.now().millisecondsSinceEpoch}.${photo.extension}';
  await supabase.storage.from('avatars').uploadBinary(path, photo.bytes, fileOptions: FileOptions(contentType: photo.contentType));
  final url = supabase.storage.from('avatars').getPublicUrl(path);
  await supabase.from('profiles').update({'profile_photo': url}).eq('user_id', user.id);
  return url;
}

/// A photo picked on the sign-up form can't be uploaded until the member is signed in (storage needs a session),
/// which - with email confirmation on - happens later. Keep it on this device and upload it at first sign-in.
Future<void> _stashPendingAvatar(String identity, Avatar photo) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pendingAvatarKey,
      jsonEncode({'identity': identity, 'type': photo.contentType, 'data': base64Encode(photo.bytes)}),
    );
  } catch (_) {}
}

Future<Profile> _applyPendingAvatar(Profile profile) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingAvatarKey);
    if (raw == null) return profile;
    final saved = jsonDecode(raw) as Map<String, dynamic>;
    final mine = [profile.email, profile.phone].whereType<String>().map((v) => v.toLowerCase());
    if (!mine.contains((saved['identity'] as String? ?? '').toLowerCase())) return profile;
    final url = await updateProfilePhoto(Avatar(base64Decode(saved['data'] as String), saved['type'] as String));
    await prefs.remove(_pendingAvatarKey);
    return profile.copyWith(profilePhoto: url);
  } catch (_) {
    return profile;
  }
}

/* ---------- session + profile ---------- */

Future<void> clearBrokenSession() async {
  try {
    await supabase.auth.signOut(scope: SignOutScope.local);
  } catch (_) {}
}

/// Returns the signed-in member's profile, or null when nobody is signed in (or the saved session is dead).
/// Throws only for real problems (offline, database error) so screens can offer a retry.
Future<Profile?> getProfile() async {
  if (supabase.auth.currentSession == null) return null;

  User? user;
  try {
    user = (await supabase.auth.getUser()).user;
  } catch (error) {
    if (isStaleSessionError(error)) {
      await clearBrokenSession();
      return null;
    }
    throw toAppError(error);
  }
  if (user == null) return null;

  Map<String, dynamic>? row;
  try {
    row = await supabase.from('profiles').select(_profileFields).eq('user_id', user.id).maybeSingle();
  } catch (error) {
    throw toAppError(error);
  }

  if (row == null) {
    // The sign-up trigger normally creates the profile. If it didn't (account made before the SQL was installed,
    // or created from the Supabase dashboard), build it now instead of locking the member out.
    try {
      final ensured = await supabase.rpc('ensure_my_profile');
      final first = ensured is List ? (ensured.isEmpty ? null : ensured.first) : ensured;
      if (first is Map && first['user_id'] != null) row = Map<String, dynamic>.from(first);
    } catch (error) {
      final d = describeAuthError(error);
      throw AppAuthError(
        d.code == 'db_outdated'
            ? d.message
            : 'Your account profile could not be created. Please try again, or ask an administrator to run sql/setup_project.sql.',
        code: 'profile_missing',
        cause: error,
      );
    }
    if (row == null) {
      throw AppAuthError('Your account profile is missing. Please contact an administrator.', code: 'profile_missing');
    }
  }

  final profile = Profile.fromMap(row, userId: user.id, fallbackEmail: user.email, fallbackPhone: user.phone);
  return _applyPendingAvatar(profile);
}

/// Loads the profile and enforces the approval rule. Returns null (and signs out) if the member is not approved.
/// [pendingApproval] is set so the login screen can explain why.
class ProfileResult {
  final Profile? profile;
  final bool pendingApproval;
  const ProfileResult(this.profile, {this.pendingApproval = false});
}

Future<ProfileResult> loadApprovedProfile() async {
  final profile = await getProfile();
  if (profile == null) return const ProfileResult(null);
  if (profile.registrationStatus != 'APPROVED') {
    await clearBrokenSession();
    return const ProfileResult(null, pendingApproval: true);
  }
  return ProfileResult(profile);
}


/// Marks a sign-in / sign-up step as in progress so the session listener doesn't also react to the
/// `signedIn` event the SDK emits for it (the screen finishes the flow itself, with its success animation).
class AuthFlow {
  static int _active = 0;
  static bool get active => _active > 0;

  static Future<T> run<T>(Future<T> Function() f) async {
    _active++;
    try {
      return await f();
    } finally {
      // Released a little later: the SDK's event is delivered asynchronously, possibly after f() returns.
      Future.delayed(const Duration(seconds: 3), () => _active--);
    }
  }
}

Future<Profile> login(String identifier, String password) => AuthFlow.run(() => _login(identifier, password));

Future<RegisterResult> register({
  required String email,
  required String password,
  required String fullName,
  required String phone,
  required String deliveryChannel,
  required String nationality,
  required String occupation,
  Avatar? photo,
}) =>
    AuthFlow.run(() => _register(
          email: email,
          password: password,
          fullName: fullName,
          phone: phone,
          deliveryChannel: deliveryChannel,
          nationality: nationality,
          occupation: occupation,
          photo: photo,
        ));

Future<Profile> verifyEmailCode(String email, String token) => AuthFlow.run(() => _verifyEmailCode(email, token));

Future<Profile> verifyPhoneSignup(String phone, String token, Avatar? photo) =>
    AuthFlow.run(() => _verifyPhoneSignup(phone, token, photo));

/* ---------- sign in ---------- */

Future<Profile> _login(String identifier, String password) async {
  final value = identifier.trim();
  final byEmail = isEmail(value);
  final phone = byEmail ? null : normalizePhone(value, AppConfig.defaultCountryCode);
  if (!byEmail && phone == null) {
    throw AppAuthError('Enter a valid email address or phone number.', code: 'invalid_identifier');
  }
  if (password.isEmpty) throw AppAuthError('Enter your password.', code: 'missing_password');

  try {
    await supabase.auth.signInWithPassword(
      email: byEmail ? value.toLowerCase() : null,
      phone: phone,
      password: password,
    );
  } catch (error) {
    throw toAppError(error);
  }

  final result = await loadApprovedProfile();
  if (result.pendingApproval) {
    throw AppAuthError('Your registration is awaiting admin approval.', code: 'pending_approval');
  }
  final profile = result.profile;
  if (profile == null) {
    throw AppAuthError("You're signed in, but we couldn't load your account. Please try again.", code: 'profile_unavailable');
  }
  return profile;
}

/* ---------- sign up ---------- */

class RegisterResult {
  final bool signedIn;
  final bool alreadyRegistered;
  final bool confirmationRequired;
  final String channel; // 'email' | 'phone'
  final String email;
  final String? phone;
  final Profile? profile;
  const RegisterResult({
    this.signedIn = false,
    this.alreadyRegistered = false,
    this.confirmationRequired = false,
    this.channel = 'email',
    this.email = '',
    this.phone,
    this.profile,
  });
}

/// The email address is the account's sign-in identity whenever one is given - even if the member prefers to
/// *receive* scriptures by SMS. Phone-only sign-up is only used when no email is entered, and then needs the SMS code.
Future<RegisterResult> _register({
  required String email,
  required String password,
  required String fullName,
  required String phone,
  required String deliveryChannel,
  required String nationality,
  required String occupation,
  Avatar? photo,
}) async {
  final cleanEmail = email.trim().toLowerCase();
  final normalizedPhone = normalizePhone(phone, AppConfig.defaultCountryCode);
  if (phone.trim().isNotEmpty && normalizedPhone == null) {
    throw AppAuthError('Enter a valid phone number with its country code, for example +233 24 123 4567.');
  }
  if (deliveryChannel == 'phone' && normalizedPhone == null) {
    throw AppAuthError('Enter a valid phone number with its country code.');
  }
  if (cleanEmail.isEmpty && normalizedPhone == null) throw AppAuthError('Enter your email address or phone number.');
  if (cleanEmail.isNotEmpty && !isEmail(cleanEmail)) throw AppAuthError('Enter a valid email address.');
  if (!validPassword(password)) throw AppAuthError('Password needs 8+ characters, a capital letter and a number.');

  final meta = <String, dynamic>{
    'full_name': fullName.trim(),
    'phone': normalizedPhone,
    'email': cleanEmail.isEmpty ? null : cleanEmail,
    'delivery_channel': deliveryChannel == 'phone' ? 'phone' : 'email',
    'nationality': nationality.trim(),
    'occupation': occupation.trim(),
  };
  final usePhoneIdentity = cleanEmail.isEmpty;

  AuthResponse res;
  try {
    res = await supabase.auth.signUp(
      email: usePhoneIdentity ? null : cleanEmail,
      phone: usePhoneIdentity ? normalizedPhone : null,
      password: password,
      data: meta,
      emailRedirectTo: usePhoneIdentity ? null : AppConfig.authRedirect,
    );
  } catch (error) {
    throw toAppError(error);
  }

  if (isAlreadyRegistered(res.user?.identities, hasUser: res.user != null)) {
    return RegisterResult(alreadyRegistered: true, email: cleanEmail, phone: normalizedPhone);
  }

  if (res.session == null) {
    if (photo != null) await _stashPendingAvatar(cleanEmail.isEmpty ? normalizedPhone! : cleanEmail, photo);
    return RegisterResult(
      confirmationRequired: true,
      channel: usePhoneIdentity ? 'phone' : 'email',
      email: cleanEmail,
      phone: normalizedPhone,
    );
  }

  final result = await loadApprovedProfile();
  final loadedProfile = result.profile;
  if (loadedProfile == null) {
    throw AppAuthError("Your account was created, but we couldn't sign you in. Please sign in.", code: 'profile_unavailable');
  }
  Profile profile = loadedProfile;
  if (photo != null) {
    try {
      profile = profile.copyWith(profilePhoto: await updateProfilePhoto(photo));
    } catch (photoError) {
      throw AppAuthError(
          'Your account was created, but the photo could not be saved. Add it from your profile after signing in. ${toAppError(photoError).message}');
    }
  }
  return RegisterResult(signedIn: true, profile: profile);
}

/// Completes sign-up with the code from the confirmation email (an alternative to tapping the link).
Future<Profile> _verifyEmailCode(String email, String token) async {
  final code = cleanOtp(token);
  final address = email.trim().toLowerCase();
  try {
    await supabase.auth.verifyOTP(email: address, token: code, type: OtpType.signup);
  } catch (first) {
    try {
      // Already-confirmed accounts (e.g. the link was tapped first) use the generic email code type.
      await supabase.auth.verifyOTP(email: address, token: code, type: OtpType.email);
    } catch (_) {
      throw toAppError(first);
    }
  }
  final loadedProfile = (await loadApprovedProfile()).profile;
  if (loadedProfile == null) {
    throw AppAuthError('Your email is confirmed. Please sign in.', code: 'profile_unavailable', action: 'signin');
  }
  return loadedProfile;
}

/// Sends the confirmation email again. Supabase allows one per minute per address.
Future<void> resendConfirmation(String email) async {
  final address = email.trim().toLowerCase();
  if (!isEmail(address)) throw AppAuthError('Enter your email address first.', code: 'invalid_identifier');
  try {
    await supabase.auth.resend(type: OtpType.signup, email: address, emailRedirectTo: AppConfig.authRedirect);
  } catch (error) {
    throw toAppError(error);
  }
}

Future<void> requestPasswordReset(String email) async {
  final address = email.trim().toLowerCase();
  if (!isEmail(address)) throw AppAuthError('Enter the email address you signed up with.', code: 'invalid_identifier');
  try {
    await supabase.auth.resetPasswordForEmail(address, redirectTo: AppConfig.authRedirect);
  } catch (error) {
    throw toAppError(error);
  }
}

Future<void> resendPhoneCode(String phone) async {
  try {
    await supabase.auth.resend(type: OtpType.sms, phone: phone);
  } catch (error) {
    throw toAppError(error);
  }
}

Future<Profile> _verifyPhoneSignup(String phone, String token, Avatar? photo) async {
  try {
    await supabase.auth.verifyOTP(phone: phone, token: cleanOtp(token), type: OtpType.sms);
  } catch (error) {
    throw toAppError(error);
  }
  final loadedProfile = (await loadApprovedProfile()).profile;
  if (loadedProfile == null) {
    throw AppAuthError('Your phone is verified. Please sign in.', code: 'profile_unavailable', action: 'signin');
  }
  Profile profile = loadedProfile;
  if (photo != null) {
    try {
      profile = profile.copyWith(profilePhoto: await updateProfilePhoto(photo));
    } catch (_) {/* the photo can be added later from the profile */}
  }
  return profile;
}

Future<void> updatePassword(String newPassword) async {
  try {
    await supabase.auth.updateUser(UserAttributes(password: newPassword));
  } catch (error) {
    throw toAppError(error);
  }
}

/// Signs out of *this* device only. (supabase defaults to signing the member out everywhere.)
Future<void> logout() async {
  try {
    await supabase.auth.signOut(scope: SignOutScope.local);
  } catch (_) {}
}
