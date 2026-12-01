import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth_helpers.dart';
import '../core/auth_service.dart';
import '../core/chime.dart';
import '../core/session.dart';
import '../widgets/common.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identity = TextEditingController();
  final _password = TextEditingController();
  final _cooldown = Cooldown();

  String? _problem;
  bool _problemResend = false;
  bool _pending = false;
  bool _busy = false;
  bool _success = false;
  String _resendLabel = 'Send a new confirmation email';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final saved = p.getString(lastIdentityKey);
      if (saved != null && mounted && _identity.text.isEmpty) {
        _identity.text = saved;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final link = SessionScope.of(context).linkError;
    if (link != null && _problem == null) {
      _problem = link;
      _problemResend =
          RegExp(r'expired|invalid', caseSensitive: false).hasMatch(link);
    }
  }

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    _cooldown.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = SessionScope.of(context);
    final identity = _identity.text.trim();
    if (identity.isEmpty || _password.text.isEmpty) {
      toast(context, 'Enter your email or phone number and your password.',
          ToastType.error);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _problem = null;
      _pending = false;
      _busy = true;
    });
    try {
      final profile = await login(identity, _password.text);
      (await SharedPreferences.getInstance())
          .setString(lastIdentityKey, identity);
      session.clearLinkError();
      if (!mounted) return;
      setState(() => _success = true);
      Chime
          .play(); // plays the reveal chime as the scripture screen opens (the web unlocked audio at this tap)
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      session.signedIn(profile);
    } catch (err) {
      if (!mounted) return;
      final e = toAppError(err);
      setState(() {
        _busy = false;
        _success = false;
        if (e.code == 'pending_approval') {
          _pending = true;
        } else {
          _problem = e.message.isEmpty
              ? 'Could not sign in. Please try again.'
              : e.message;
          _problemResend = e.action == 'resend';
        }
        if (e.action == 'relogin') _password.clear();
      });
    }
  }

  Future<void> _resend() async {
    final address = _identity.text.trim();
    if (!isEmail(address)) {
      toast(context, 'Type your email address in the box above first.',
          ToastType.error);
      return;
    }
    try {
      await resendConfirmation(address);
      toast(
          context,
          'Confirmation email sent. Check your inbox and spam folder.',
          ToastType.success);
      _cooldown.start(60, () {
        if (mounted) {
          setState(() => _resendLabel = _cooldown.active
              ? 'Send a new confirmation email (${_cooldown.left}s)'
              : 'Send a new confirmation email');
        }
      });
    } catch (err) {
      toast(context, toAppError(err).message, ToastType.error);
    }
  }

  Future<void> _forgot() async {
    final value = _identity.text.trim();
    if (value.isEmpty) {
      return toast(
          context,
          'Enter your email address to request a password reset',
          ToastType.error);
    }
    if (!isEmail(value)) {
      return toast(
          context,
          'Password reset works with an email address. Contact an administrator if you have a phone-only account.',
          ToastType.error);
    }
    try {
      await requestPasswordReset(value);
      toast(
          context,
          'If that account exists, a password reset link has been sent.',
          ToastType.success);
    } catch (err) {
      toast(context, toAppError(err).message, ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      overlay: BusyOverlay(
        visible: _busy,
        success: _success,
        text: 'Signing you in…',
        successTitle: 'Signed in successfully',
        successMessage: 'Opening your scripture…',
      ),
      children: [
        const AuthTitle('Welcome Back', 'Sign in to your account'),
        if (_pending)
          const MsgBox(
              child: Text('Your registration is awaiting admin approval.')),
        if (_problem != null)
          MsgBox(
            error: true,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_problem!),
              if (_problemResend)
                LinkButton(_resendLabel,
                    onPressed: _cooldown.active ? null : _resend),
            ]),
          ),
        const FieldLabel('Email or phone number'),
        TextField(
          controller: _identity,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.mail_outline_rounded)),
        ),
        const FieldLabel('Password'),
        PasswordField(
            controller: _password,
            prefixIcon: Icons.lock_outline_rounded,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit()),
        const SizedBox(height: 18),
        DPButton('Login',
            icon: Icons.login_rounded,
            onPressed: _submit,
            busy: _busy && !_success),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          LinkButton('Forgot password?', onPressed: _forgot),
          LinkButton('Create account',
              onPressed: () => Navigator.pushReplacement(context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen()))),
        ]),
      ],
    );
  }
}
