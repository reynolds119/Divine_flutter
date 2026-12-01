import 'package:flutter/material.dart';

import '../core/auth_helpers.dart';
import '../core/auth_service.dart';
import '../core/models.dart';
import '../core/push_service.dart';
import '../core/session.dart';
import '../config.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/top_header.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const ProfileScreen({super.key, this.onBack});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _nat = TextEditingController();
  final _occ = TextEditingController();
  final _newPw = TextEditingController();
  String _channel = 'email';
  Avatar? _localPhoto;
  bool _seeded = false;
  bool _savingProfile = false;
  bool _savingPw = false;
  bool _pushBusy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _nat, _occ, _newPw]) {
      c.dispose();
    }
    super.dispose();
  }

  void _seed(Profile p) {
    if (_seeded) return;
    _seeded = true;
    _name.text = p.fullName ?? '';
    _phone.text = p.phone ?? '';
    _nat.text = p.nationality ?? '';
    _occ.text = p.occupation ?? '';
    _channel = p.email == null ? 'phone' : p.deliveryChannel;
  }

  Future<void> _pickPhoto(Session session) async {
    try {
      final photo = await pickAvatar();
      if (photo == null) return;
      setState(() => _localPhoto = photo);
      final url = await updateProfilePhoto(photo);
      session.updateProfile(session.profile!.copyWith(profilePhoto: url));
      if (mounted) toast(context, 'Photo updated', ToastType.success);
    } catch (e) {
      if (mounted) toast(context, toAppError(e).message, ToastType.error);
    }
  }

  Future<void> _saveProfile(Session session) async {
    final p = session.profile!;
    final typed = _phone.text.trim();
    final phone = typed.isEmpty
        ? null
        : normalizePhone(typed, AppConfig.defaultCountryCode);
    if (typed.isNotEmpty && phone == null) {
      return toast(
          context,
          'Enter a valid phone number with its country code, for example +233 24 123 4567.',
          ToastType.error);
    }
    if (_channel == 'phone' && phone == null) {
      return toast(
          context,
          'Enter your phone number to receive scriptures by SMS.',
          ToastType.error);
    }
    setState(() => _savingProfile = true);
    try {
      await supabase.from('profiles').update({
        'full_name': _name.text.trim(),
        'phone': phone,
        'delivery_channel': _channel,
        'nationality': _nat.text.trim(),
        'occupation': _occ.text.trim(),
      }).eq('user_id', p.userId);
      if (phone != null) _phone.text = phone;
      session.updateProfile(p.copyWith(
        fullName: _name.text.trim(),
        phone: phone,
        deliveryChannel: _channel,
        nationality: _nat.text.trim(),
        occupation: _occ.text.trim(),
      ));
      if (mounted) toast(context, 'Profile saved', ToastType.success);
    } catch (e) {
      if (mounted) toast(context, toAppError(e).message, ToastType.error);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    if (!validPassword(_newPw.text)) {
      return toast(context, 'Password is too weak', ToastType.error);
    }
    setState(() => _savingPw = true);
    try {
      await updatePassword(_newPw.text);
      _newPw.clear();
      if (mounted) toast(context, 'Password changed', ToastType.success);
    } catch (e) {
      if (mounted) toast(context, toAppError(e).message, ToastType.error);
    } finally {
      if (mounted) setState(() => _savingPw = false);
    }
  }

  Future<void> _enablePush(Profile p) async {
    setState(() => _pushBusy = true);
    try {
      await PushService.enable(p.userId);
      if (mounted) toast(context, 'Alerts enabled', ToastType.success);
    } catch (e) {
      if (mounted) {
        toast(context, e.toString().replaceFirst('Exception: ', ''),
            ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _pushBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final p = session.profile;
    if (p == null) return const SizedBox.shrink();
    _seed(p);
    final c = context.dp;
    final hasEmail = p.email != null;
    final needPhone = _channel == 'phone';

    ImageProvider? image;
    if (_localPhoto != null) {
      image = MemoryImage(_localPhoto!.bytes);
    } else if (p.profilePhoto != null) {
      image = NetworkImage(p.profilePhoto!);
    }

    return Column(children: [
      TopHeader(
          caption: 'My profile', title: 'My Profile', onBack: widget.onBack),
      Expanded(
        child: PageBody(children: [
          _profileHero(p, image, session),
          DPCard(
            padding: const EdgeInsets.fromLTRB(13, 5, 13, 13),
            child: Column(children: [
              _detailRow(Icons.person_outline_rounded, 'Full name', _name,
                  textCapitalization: TextCapitalization.words),
              _rowDivider(),
              _detailRow(Icons.call_outlined, 'Phone number', _phone,
                  keyboardType: TextInputType.phone,
                  hint: needPhone ? 'Required' : 'Add phone number'),
              _rowDivider(),
              _channelRow(hasEmail),
              _rowDivider(),
              _detailRow(Icons.flag_outlined, 'Nationality', _nat,
                  hint: 'Add nationality'),
              _rowDivider(),
              _detailRow(Icons.work_outline_rounded, 'Occupation', _occ,
                  hint: 'Add occupation',
                  textCapitalization: TextCapitalization.sentences),
              if (!hasEmail)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    'This account has no email address, so scriptures can only be sent by SMS.',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ),
              const SizedBox(height: 12),
              DPButton('Save profile',
                  icon: Icons.save_outlined,
                  busy: _savingProfile,
                  busyLabel: 'Saving…',
                  onPressed: () => _saveProfile(session)),
            ]),
          ),
          DPCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Account security',
                  style: TextStyle(fontFamily: DP.serif, fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Choose a strong password to protect your account.',
                  style:
                      TextStyle(color: c.muted, fontSize: 12.5, height: 1.4)),
              const FieldLabel('New password',
                  hint: '(8+ chars, 1 capital, 1 number)'),
              PasswordField(
                  controller: _newPw,
                  onChanged: (_) => setState(() {}),
                  autofillHints: const [AutofillHints.newPassword]),
              StrengthMeter(_newPw.text),
              const SizedBox(height: 12),
              DPButton('Change password',
                  busy: _savingPw,
                  busyLabel: 'Saving…',
                  onPressed: _changePassword),
            ]),
          ),
          DPCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.notifications_active_outlined,
                    color: DP.gold, size: 20),
                const SizedBox(width: 8),
                const Text('Scripture alerts',
                    style:
                        TextStyle(fontFamily: DP.serif, fontSize: 17, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 6),
              Text(
                  'Get a notification when your daily scripture arrives, even when the app is closed.',
                  style: TextStyle(color: c.muted, height: 1.4)),
              const SizedBox(height: 12),
              DPButton('Enable notifications',
                  busy: _pushBusy, onPressed: () => _enablePush(p)),
            ]),
          ),
          DPButton('Log out of Divine Passport',
              style: BtnStyle.ghost, onPressed: () => session.signOut()),
        ]),
      ),
    ]);
  }

  Widget _profileHero(Profile profile, ImageProvider? image, Session session) {
    final name = (profile.fullName ?? '').trim();
    return Container(
      height: 191,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DP.radius),
        border: Border.all(color: const Color(0xFFD8E4F2)),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF1E4F87).withValues(alpha: .08),
              blurRadius: 16,
              offset: const Offset(0, 5))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DP.radius),
        child: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0874E8), Color(0xFF0756C5)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ClipPath(
              clipper: _ProfileWaveClipper(),
              child: const ColoredBox(color: Colors.white),
            ),
          ),
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Stack(alignment: Alignment.bottomRight, children: [
              AvatarPick(
                  image: image, size: 78, onTap: () => _pickPhoto(session)),
              IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.only(right: 4, bottom: 1),
                  width: 27,
                  height: 27,
                  decoration: BoxDecoration(
                    color: DP.blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      size: 14, color: Colors.white),
                ),
              ),
            ]),
          ),
          Positioned(
            top: 111,
            left: 14,
            right: 14,
            child: Column(children: [
              Text(
                name.isEmpty ? 'Welcome to your profile' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: DP.navy, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(profile.email ?? profile.phone ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: DP.navy2, fontSize: 11.5)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _detailRow(
    IconData icon,
    String label,
    TextEditingController controller, {
    String? hint,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return SizedBox(
      height: 56,
      child: Row(children: [
        Icon(icon, size: 20, color: DP.navy2),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: context.dp.muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600)),
              TextField(
                controller: controller,
                keyboardType: keyboardType,
                textCapitalization: textCapitalization,
                style: const TextStyle(
                    color: DP.navy,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(
                      color: context.dp.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                  isDense: true,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: DP.navy2, size: 21),
      ]),
    );
  }

  Widget _channelRow(bool hasEmail) => SizedBox(
        height: 56,
        child: Row(children: [
          const Icon(Icons.mail_outline_rounded, size: 20, color: DP.navy2),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Receive my scripture by',
                    style: TextStyle(
                        color: context.dp.muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600)),
                DropdownButtonFormField<String>(
                  initialValue: _channel,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  items: [
                    DropdownMenuItem(
                        value: 'email',
                        enabled: hasEmail,
                        child: const Text('Email')),
                    const DropdownMenuItem(
                        value: 'phone', child: Text('Phone (SMS)')),
                  ],
                  onChanged: (value) =>
                      setState(() => _channel = value ?? _channel),
                ),
              ],
            ),
          ),
        ]),
      );

  Widget _rowDivider() => const Divider(height: 1, color: Color(0xFFE6EDF6));
}

class _ProfileWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 58)
    ..cubicTo(size.width * .28, 12, size.width * .72, 12, size.width, 58)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
