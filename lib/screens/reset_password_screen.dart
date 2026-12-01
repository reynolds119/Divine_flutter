import 'package:flutter/material.dart';

import '../core/auth_helpers.dart';
import '../core/auth_service.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// Opened when a password-recovery email link brings the member back into the app.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _email = TextEditingController();
  final _cooldown = Cooldown();
  bool _saving = false;
  bool _sending = false;
  String _requestLabel = 'Email me a new link';

  bool get _hasSession => supabase.auth.currentSession != null;

  @override
  void dispose() {
    _password.dispose();
    _email.dispose();
    _cooldown.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final session = SessionScope.of(context);
    if (!validPassword(_password.text)) {
      return toast(
          context,
          'Use at least 8 characters, including one capital letter and one number.',
          ToastType.error);
    }
    setState(() => _saving = true);
    try {
      await updatePassword(_password.text);
      toast(context, 'Password updated. Opening your account…',
          ToastType.success);
      session.finishRecovery();
      await session.refresh();
    } catch (e) {
      toast(context, toAppError(e).message, ToastType.error);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _requestLink() async {
    setState(() => _sending = true);
    try {
      await requestPasswordReset(_email.text);
      toast(
          context,
          'If that account exists, a new link is on its way. Check your inbox and spam folder.',
          ToastType.success);
      _cooldown.start(60, () {
        if (mounted) {
          setState(() => _requestLabel = _cooldown.active
              ? 'Email me a new link (${_cooldown.left}s)'
              : 'Email me a new link');
        }
      });
    } catch (e) {
      toast(context, toAppError(e).message, ToastType.error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _back() async {
    final session = SessionScope.of(context);
    // Leaving without choosing a password: end the recovery session so the member lands on the landing page.
    await session.signOut();
    session.finishRecovery();
  }

  @override
  Widget build(BuildContext context) {
    final hasSession = _hasSession;
    return AuthScaffold(children: [
      AuthTitle(
          hasSession ? 'Set a new password' : 'Link problem',
          hasSession
              ? 'Choose a new password for your account.'
              : "We couldn't find an active reset link. Enter your email and we'll send a new one."),
      if (hasSession) ...[
        const FieldLabel('New password',
            hint: '(8+ characters, 1 capital, 1 number)'),
        PasswordField(
            controller: _password,
            prefixIcon: Icons.lock_outline_rounded,
            onChanged: (_) => setState(() {}),
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _save()),
        StrengthMeter(_password.text),
        const SizedBox(height: 14),
        DPButton('Save password',
            icon: Icons.lock_reset_rounded,
            onPressed: _save,
            busy: _saving,
            busyLabel: 'Saving…'),
      ] else ...[
        const FieldLabel('Email address'),
        TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
                hintText: 'Enter your email address',
                prefixIcon: Icon(Icons.mail_outline_rounded))),
        const SizedBox(height: 14),
        DPButton(_requestLabel,
            icon: Icons.email_outlined,
            onPressed: _cooldown.active ? null : _requestLink,
            busy: _sending,
            busyLabel: 'Sending…'),
      ],
      const SizedBox(height: 14),
      Center(child: LinkButton('Back to sign in', onPressed: _back)),
    ]);
  }
}
