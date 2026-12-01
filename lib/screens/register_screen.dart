import 'package:flutter/material.dart';

import '../core/auth_helpers.dart';
import '../core/auth_service.dart';
import '../core/chime.dart';
import '../core/session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

const _nationalities = [
  'Ghanaian',
  'Nigerian',
  'Togolese',
  'Ivorian',
  'Kenyan',
  'South African',
  'British',
  'American'
];

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _nat = TextEditingController();
  final _occ = TextEditingController();
  final _phone = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  final _code = TextEditingController();
  final _cooldown = Cooldown();

  String _channel = 'email';
  Avatar? _photo;
  String? _emailFix;
  String? _problem;
  bool _problemSignin = false;
  bool _busy = false;
  bool _success = false;
  String _successTitle = 'Successfully signed up';
  bool _codeBusy = false;

  // Step 2 (verify) state
  bool _verifying = false;
  String _pendingMode = 'email';
  String _pendingEmail = '';
  String? _pendingPhone;
  String _resendLabel = '';

  bool get _sms => _channel == 'phone';

  @override
  void dispose() {
    for (final c in [_name, _email, _nat, _occ, _phone, _pw, _pw2, _code]) {
      c.dispose();
    }
    _cooldown.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final a = await pickAvatar();
      if (a != null) setState(() => _photo = a);
    } catch (e) {
      toast(context, toAppError(e).message, ToastType.error);
    }
  }

  void _checkEmailTypo() =>
      setState(() => _emailFix = suggestEmailFix(_email.text));

  Future<void> _submit() async {
    final session = SessionScope.of(context);
    String v(TextEditingController c) => c.text.trim();
    void err(String m) => toast(context, m, ToastType.error);

    if (v(_name).isEmpty || v(_nat).isEmpty || v(_occ).isEmpty) {
      return err('Please fill in all required fields');
    }
    if (_channel == 'email' && v(_email).isEmpty) {
      return err('Enter your email address to receive scriptures by email');
    }
    if (v(_email).isNotEmpty && !isEmail(v(_email))) {
      return err('Enter a valid email address');
    }
    if (_sms && v(_phone).isEmpty) {
      return err('Enter your phone number to receive scriptures by phone');
    }
    if (v(_email).isEmpty && v(_phone).isEmpty) {
      return err('Enter your email address or phone number');
    }
    if (!validPassword(_pw.text)) {
      return err('Password needs 8+ characters, a capital letter and a number');
    }
    if (_pw.text != _pw2.text) {
      return err('Passwords do not match');
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _problem = null;
      _busy = true;
      _success = false;
    });
    final started = DateTime.now();
    try {
      final result = await register(
        email: v(_email),
        password: _pw.text,
        fullName: v(_name),
        phone: v(_phone),
        deliveryChannel: _channel,
        nationality: v(_nat),
        occupation: v(_occ),
        photo: _photo,
      );
      final elapsed = DateTime.now().difference(started).inMilliseconds;
      if (elapsed < 900) {
        await Future.delayed(Duration(milliseconds: 900 - elapsed));
      }
      if (!mounted) return;

      if (result.alreadyRegistered) {
        setState(() {
          _busy = false;
          _problem =
              'An account with this email already exists. Sign in instead, or use “Forgot password?” on the sign-in page if you don\'t remember it.';
          _problemSignin = true;
        });
      } else if (result.signedIn) {
        _finish('Signed in successfully', result.profile!, session);
      } else if (result.confirmationRequired) {
        setState(() {
          _busy = false;
          _verifying = true;
          _pendingMode = result.channel;
          _pendingEmail = result.email;
          _pendingPhone = result.phone;
        });
        _startResendCooldown();
      }
    } catch (e) {
      if (!mounted) return;
      final ae = toAppError(e);
      setState(() {
        _busy = false;
        _problem = ae.message;
        _problemSignin = ae.action == 'signin';
      });
    }
  }

  Future<void> _finish(String title, dynamic profile, Session session) async {
    setState(() {
      _busy = true;
      _success = true;
      _successTitle = title;
    });
    Chime.play();
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    session.signedIn(profile);
  }

  void _startResendCooldown() {
    final base = _pendingMode == 'phone' ? 'Resend code' : 'Resend email';
    _cooldown.start(60, () {
      if (mounted) {
        setState(() => _resendLabel =
            _cooldown.active ? '$base (${_cooldown.left}s)' : base);
      }
    });
  }

  Future<void> _confirmCode() async {
    final session = SessionScope.of(context);
    final code = cleanOtp(_code.text);
    if (!isPlausibleOtp(code)) {
      return toast(
          context,
          'Enter the code exactly as it appears in the message.',
          ToastType.error);
    }
    setState(() => _codeBusy = true);
    try {
      final profile = _pendingMode == 'phone'
          ? await verifyPhoneSignup(_pendingPhone!, code, _photo)
          : await verifyEmailCode(_pendingEmail, code);
      if (!mounted) return;
      await _finish(
          _pendingMode == 'phone' ? 'Phone verified' : 'Email confirmed',
          profile,
          session);
    } catch (e) {
      toast(context, toAppError(e).message, ToastType.error);
    } finally {
      if (mounted) setState(() => _codeBusy = false);
    }
  }

  Future<void> _resend() async {
    try {
      if (_pendingMode == 'phone') {
        await resendPhoneCode(_pendingPhone!);
      } else {
        await resendConfirmation(_pendingEmail);
      }
      toast(
          context,
          _pendingMode == 'phone'
              ? 'A new code is on its way.'
              : 'Email sent again. Check your inbox and spam folder.',
          ToastType.success);
      _startResendCooldown();
    } catch (e) {
      toast(context, toAppError(e).message, ToastType.error);
    }
  }

  void _backToForm() {
    _cooldown.cancel();
    setState(() {
      _verifying = false;
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_verifying,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _verifying) _backToForm();
      },
      child: AuthScaffold(
        overlay: BusyOverlay(
          visible: _busy,
          success: _success,
          text: 'Creating your account…',
          successTitle: _successTitle,
          successMessage: 'Preparing your account…',
        ),
        children: _verifying ? _verifyStep() : _formStep(),
      ),
    );
  }

  List<Widget> _formStep() {
    final c = context.dp;
    return [
      const AuthTitle(
          'Create Your Account', 'Receive a scripture made for you'),
      if (_problem != null)
        MsgBox(
          error: true,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_problem!),
            if (_problemSignin)
              LinkButton('Go to sign in',
                  onPressed: () => Navigator.pushReplacement(context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()))),
          ]),
        ),
      AvatarPick(
          image: _photo == null ? null : MemoryImage(_photo!.bytes),
          size: 84,
          onTap: _pickPhoto),
      const FieldLabel('Full name'),
      TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          decoration: const InputDecoration(
              hintText: 'Enter your full name',
              prefixIcon: Icon(Icons.person_outline_rounded))),
      FieldLabel('Email',
          hint: _sms
              ? '(recommended, used to sign in)'
              : '(required for email delivery)'),
      Focus(
        onFocusChange: (focused) {
          if (!focused) _checkEmailTypo();
        },
        child: TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
              hintText: 'Enter your email address',
              prefixIcon: Icon(Icons.mail_outline_rounded)),
        ),
      ),
      if (_emailFix != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Did you mean ',
                style: TextStyle(fontSize: 13, color: c.muted)),
            LinkButton(_emailFix!,
                onPressed: () => setState(() {
                      _email.text = _emailFix!;
                      _emailFix = null;
                    })),
            Text('?', style: TextStyle(fontSize: 13, color: c.muted)),
          ]),
        ),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FieldLabel('Nationality'),
            Autocomplete<String>(
              optionsBuilder: (t) => t.text.isEmpty
                  ? _nationalities
                  : _nationalities.where(
                      (n) => n.toLowerCase().contains(t.text.toLowerCase())),
              onSelected: (s) => _nat.text = s,
              fieldViewBuilder: (ctx, controller, focus, onSubmit) => TextField(
                controller: controller,
                focusNode: focus,
                textInputAction: TextInputAction.next,
                onChanged: (v) => _nat.text = v,
                decoration: const InputDecoration(
                  hintText: 'Select nationality',
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FieldLabel('Occupation'),
            TextField(
                controller: _occ,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    hintText: 'Select occupation',
                    prefixIcon: Icon(Icons.work_outline_rounded))),
          ]),
        ),
      ]),
      FieldLabel('Phone number',
          hint: _sms ? '(required for SMS)' : '(optional)'),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.telephoneNumber],
        decoration: const InputDecoration(
            hintText: '+233 24 123 4567',
            prefixIcon: Icon(Icons.call_outlined)),
      ),
      const FieldLabel('Where do you want to receive your scripture?'),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(
              value: 'email',
              label: Text('Email'),
              icon: Icon(Icons.email_outlined)),
          ButtonSegment(
              value: 'phone',
              label: Text('Phone (SMS)'),
              icon: Icon(Icons.sms_outlined)),
        ],
        selected: {_channel},
        showSelectedIcon: false,
        onSelectionChanged: (s) => setState(() => _channel = s.first),
      ),
      if (_sms)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              'Tip: add your email too. It lets you sign in with it and reset your password.',
              style: TextStyle(fontSize: 12.5, color: c.muted)),
        ),
      const FieldLabel('Password', hint: '(8+ chars, 1 capital, 1 number)'),
      PasswordField(
          controller: _pw,
          prefixIcon: Icons.lock_outline_rounded,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword]),
      StrengthMeter(_pw.text),
      const FieldLabel('Confirm password'),
      PasswordField(
          controller: _pw2,
          prefixIcon: Icons.lock_outline_rounded,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          autofillHints: const [AutofillHints.newPassword]),
      SizedBox(
        height: 22,
        child: _pw2.text.isNotEmpty && _pw.text != _pw2.text
            ? const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Passwords do not match',
                    style: TextStyle(color: DP.danger, fontSize: 12.5)))
            : null,
      ),
      const SizedBox(height: 8),
      DPButton('Create Account',
          icon: Icons.person_add_alt_1_rounded,
          onPressed: _submit,
          busy: _busy && !_success,
          busyLabel: 'Creating account…'),
      const SizedBox(height: 14),
      Center(
          child: LinkButton('Already have an account? Login',
              onPressed: () => Navigator.pushReplacement(context,
                  MaterialPageRoute(builder: (_) => const LoginScreen())))),
    ];
  }

  List<Widget> _verifyStep() {
    final c = context.dp;
    final sms = _pendingMode == 'phone';
    final target = sms ? (_pendingPhone ?? '') : _pendingEmail;
    return [
      const SizedBox(height: 8),
      const Center(
          child: Icon(Icons.mark_email_read_outlined,
              size: 48, color: DP.blue)),
      const SizedBox(height: 8),
      Text(sms ? 'Verify your phone' : 'Check your email',
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: DP.serif, fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Text.rich(
        TextSpan(children: [
          TextSpan(
              text: sms
                  ? 'We sent a verification code by SMS to '
                  : 'We sent a confirmation email to '),
          TextSpan(
              text: target,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const TextSpan(text: '.'),
        ]),
        textAlign: TextAlign.center,
        style: TextStyle(color: c.muted),
      ),
      if (!sms) ...[
        const SizedBox(height: 14),
        Text(
            '1. Open the email we sent (look in Spam or Promotions too).\n2. Tap Confirm my email, or type the code from the email below.',
            style: TextStyle(color: c.muted, fontSize: 13.5, height: 1.5)),
      ],
      FieldLabel(sms ? 'Verification code' : 'Confirmation code',
          hint: sms ? null : '(optional if you tapped the link)'),
      TextField(
        controller: _code,
        keyboardType: TextInputType.number,
        maxLength: 10,
        textAlign: TextAlign.center,
        autofillHints: const [AutofillHints.oneTimeCode],
        style: const TextStyle(
            fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
        decoration: const InputDecoration(hintText: '••••••', counterText: ''),
        onSubmitted: (_) => _confirmCode(),
      ),
      const SizedBox(height: 12),
      DPButton(sms ? 'Verify phone' : 'Confirm with code',
          onPressed: _confirmCode, busy: _codeBusy, busyLabel: 'Checking…'),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        LinkButton(
            _resendLabel.isEmpty
                ? (sms ? 'Resend code' : 'Resend email')
                : _resendLabel,
            onPressed: _cooldown.active ? null : _resend),
        LinkButton(sms ? 'Use a different number' : 'Use a different email',
            onPressed: _backToForm),
      ]),
      Center(
          child: LinkButton('Already confirmed? Sign in',
              onPressed: () => Navigator.pushReplacement(context,
                  MaterialPageRoute(builder: (_) => const LoginScreen())))),
    ];
  }
}
