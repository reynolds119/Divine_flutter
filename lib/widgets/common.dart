import 'dart:async';

import 'package:flutter/material.dart';

import '../core/auth_helpers.dart';
import '../theme.dart';

enum ToastType { info, success, error }

void toast(BuildContext context, String message,
    [ToastType type = ToastType.info]) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(message, style: const TextStyle(color: Colors.white)),
    backgroundColor: switch (type) {
      ToastType.error => DP.danger,
      ToastType.success => DP.ok,
      ToastType.info => DP.navy2,
    },
    duration: Duration(milliseconds: type == ToastType.error ? 6500 : 3500),
  ));
}

enum BtnStyle { primary, gold, ghost }

/// The app's full-width button (.btn, .btn.gold, .btn.ghost in the web CSS).
class DPButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final BtnStyle style;
  final IconData? icon;
  final bool busy;
  final String? busyLabel;
  const DPButton(this.label,
      {super.key,
      this.onPressed,
      this.style = BtnStyle.primary,
      this.icon,
      this.busy = false,
      this.busyLabel});

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    final enabled = onPressed != null && !busy;
    final (Gradient? gradient, Color fg, Color? fill, BorderSide? side) =
        switch (style) {
      BtnStyle.primary => (
          const LinearGradient(
              colors: [DP.blue, Color(0xFF204781)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          Colors.white,
          null,
          null
        ),
      BtnStyle.gold => (
          const LinearGradient(
              colors: [DP.goldLight, DP.gold],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          DP.navy,
          null,
          null
        ),
      BtnStyle.ghost => (null, c.text, c.surface, BorderSide(color: c.border)),
    };
    return Opacity(
      opacity: enabled ? 1 : .6,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: gradient,
            color: fill,
            borderRadius: BorderRadius.circular(DP.buttonRadius),
            border: side == null ? null : Border.fromBorderSide(side),
            boxShadow: style == BtnStyle.ghost
                ? null
                : [
                    BoxShadow(
                        color: (style == BtnStyle.gold ? DP.gold : DP.navy2)
                            .withValues(alpha: .2),
                        blurRadius: 14,
                        offset: const Offset(0, 8))
                  ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(DP.buttonRadius),
            onTap: enabled ? onPressed : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              alignment: Alignment.center,
              child: busy
                  ? Text(
                      busyLabel ?? 'Please wait…',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: fg, fontWeight: FontWeight.w600, fontSize: 15),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, size: 18, color: fg),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.w600,
                                fontSize: 15),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Underlined text button (.link-btn).
class LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const LinkButton(this.label, {super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      child: Text(label,
          style: TextStyle(
            color: onPressed == null ? c.muted : c.blueInk,
            fontWeight: FontWeight.w600,
            fontSize: 13,
            decoration: onPressed == null
                ? TextDecoration.none
                : TextDecoration.underline,
          )),
    );
  }
}

/// Field label (label { font-size:13px; font-weight:600 }) with an optional muted hint.
class FieldLabel extends StatelessWidget {
  final String text;
  final String? hint;
  const FieldLabel(this.text, {super.key, this.hint});

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: text,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        if (hint != null)
          TextSpan(
              text: ' $hint', style: TextStyle(fontSize: 13, color: c.muted)),
      ])),
    );
  }
}

/// Password input with Show / Hide (attachPasswordToggle).
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final IconData? prefixIcon;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final Iterable<String> autofillHints;
  final ValueChanged<String>? onSubmitted;
  const PasswordField({
    super.key,
    required this.controller,
    this.prefixIcon,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints = const [AutofillHints.password],
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _hidden,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      enableSuggestions: false,
      autocorrect: false,
      decoration: InputDecoration(
        prefixIcon: widget.prefixIcon == null
            ? null
            : Icon(widget.prefixIcon, color: DP.navy2),
        suffixIcon: TextButton(
          onPressed: () => setState(() => _hidden = !_hidden),
          child: Text(_hidden ? 'Show' : 'Hide',
              style: TextStyle(
                  color: context.dp.blueInk,
                  fontWeight: FontWeight.w600,
                  fontSize: 13)),
        ),
      ),
    );
  }
}

/// 4-bar strength meter + label (.meter, .meter-label).
class StrengthMeter extends StatelessWidget {
  final String password;
  const StrengthMeter(this.password, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = passwordStrength(password);
    final colors = [
      DP.danger.withValues(alpha: .9),
      const Color(0xFFF0A53A),
      const Color(0xFF7CC15A),
      DP.ok
    ];
    final activeColor = s.score == 0 ? context.dp.border : colors[s.score - 1];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 8),
      Row(children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 5,
              decoration: BoxDecoration(
                  color: i < s.score ? activeColor : context.dp.border,
                  borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 4),
      SizedBox(
          height: 16,
          child: Text(s.label.isEmpty ? '' : 'Password strength: ${s.label}',
              style: TextStyle(fontSize: 12, color: context.dp.muted))),
    ]);
  }
}

/// Inline message box (.msg, .msg.error, .msg.ok).
class MsgBox extends StatelessWidget {
  final Widget child;
  final bool error;
  final bool ok;
  const MsgBox(
      {super.key, required this.child, this.error = false, this.ok = false});

  @override
  Widget build(BuildContext context) {
    final color = error ? DP.danger : (ok ? DP.ok : DP.gold);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 13.5, height: 1.4), child: child),
    );
  }
}

/// White rounded card (.card).
class DPCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const DPCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(18)});

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(DP.radius),
        border: Border.all(color: c.border.withValues(alpha: .6)),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF1E4F87).withValues(alpha: .08),
              blurRadius: 16,
              offset: const Offset(0, 5))
        ],
      ),
      child: child,
    );
  }
}

/// Small gold pill label (.tag).
class Tag extends StatelessWidget {
  final String text;
  const Tag(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: const Color(0xFFE5F0FF),
            borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: const TextStyle(
                fontSize: 11,
                letterSpacing: .25,
                fontWeight: FontWeight.w700,
                color: DP.blue)),
      );
}

class EmptyCard extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const EmptyCard(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => DPCard(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.dp.muted, height: 1.4)),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            DPButton('Try again', onPressed: onRetry)
          ],
        ]),
      );
}

/// Circular profile photo / "Add photo" picker (.avatar-pick).
class AvatarPick extends StatelessWidget {
  final ImageProvider? image;
  final VoidCallback onTap;
  final double size;
  const AvatarPick(
      {super.key, required this.image, required this.onTap, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    return Center(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.surface2,
            border: Border.all(color: c.border, width: 2),
            image: image == null
                ? null
                : DecorationImage(image: image!, fit: BoxFit.cover),
          ),
          alignment: Alignment.center,
          child: image == null
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.camera_alt_outlined,
                      color: DP.blue, size: 22),
                  const SizedBox(height: 3),
                  Text('Add photo',
                      style: TextStyle(
                          fontSize: 11,
                          color: c.muted,
                          fontWeight: FontWeight.w600)),
                ])
              : null,
        ),
      ),
    );
  }
}

class DPBrand extends StatelessWidget {
  final bool light;
  final bool showName;
  final double iconSize;
  final double fontSize;

  const DPBrand({
    super.key,
    this.light = false,
    this.showName = true,
    this.iconSize = 42,
    this.fontSize = 15,
  });

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : DP.navy;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: iconSize,
        height: iconSize,
        child: Image.asset(
          'assets/images/logo.png',
          color: color,
          colorBlendMode: BlendMode.srcIn,
          fit: BoxFit.contain,
        ),
      ),
      if (showName) ...[
        const SizedBox(width: 8),
        Text(
          'Divine\nPassport',
          style: TextStyle(
            color: color,
            fontFamily: DP.serif,
            fontSize: fontSize,
            height: 1.02,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ]);
  }
}

/// Full-screen "Signing you in…" spinner / green tick overlay (#ov).
class BusyOverlay extends StatelessWidget {
  final bool visible;
  final bool success;
  final String text;
  final String successTitle;
  final String successMessage;
  const BusyOverlay({
    super.key,
    required this.visible,
    this.success = false,
    this.text = 'Please wait…',
    this.successTitle = 'Success',
    this.successMessage = '',
  });

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Positioned.fill(
      child: Container(
        color: context.dp.bg.withValues(alpha: .94),
        alignment: Alignment.center,
        child: success
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .4, end: 1),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF34C759), size: 92),
                ),
                const SizedBox(height: 12),
                Text(successTitle,
                    style: const TextStyle(
                        fontFamily: DP.serif, fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(successMessage, style: TextStyle(color: context.dp.muted)),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(color: DP.gold),
                const SizedBox(height: 16),
                Text(text, style: TextStyle(color: context.dp.muted)),
              ]),
      ),
    );
  }
}

/// Counts down for [seconds] and reports each tick (the web `cooldown()` helper).
class Cooldown {
  Timer? _timer;
  int left = 0;
  bool get active => left > 0;

  void start(int seconds, VoidCallback onTick) {
    _timer?.cancel();
    left = seconds;
    onTick();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      left--;
      if (left <= 0) {
        left = 0;
        t.cancel();
      }
      onTick();
    });
  }

  void cancel() {
    _timer?.cancel();
    left = 0;
  }

  void dispose() => _timer?.cancel();
}

/// Shared blue-and-white layout for login, registration, and password recovery.
class AuthScaffold extends StatelessWidget {
  final List<Widget> children;
  final Widget? overlay;
  const AuthScaffold({super.key, required this.children, this.overlay});

  @override
  Widget build(BuildContext context) {
    final heading = children.isNotEmpty && children.first is AuthTitle
        ? children.first as AuthTitle
        : null;
    final content = heading == null ? children : children.skip(1).toList();
    return Scaffold(
      backgroundColor: const Color(0xFFEAF2FC),
      body: Stack(children: [
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: const Color(0xFFD8E4F2)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF164C88).withValues(alpha: .13),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _AuthHeader(
                          title: heading?.title ?? 'Divine Passport',
                          subtitle: heading?.subtitle ?? '',
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(17, 15, 17, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: content,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (overlay != null) overlay!,
      ]),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const _AuthHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 190,
        child: Stack(fit: StackFit.expand, children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0874E8), Color(0xFF0756C5)],
              ),
            ),
          ),
          Positioned.fill(
            child: ClipPath(
              clipper: _AuthWaveClipper(),
              child: const ColoredBox(color: Color(0xFFF2F7FD)),
            ),
          ),
          Column(children: [
            SizedBox(
              height: 48,
              child: Stack(alignment: Alignment.center, children: [
                if (Navigator.of(context).canPop())
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
                const DPBrand(light: true, iconSize: 38, fontSize: 13),
              ]),
            ),
            const SizedBox(height: 7),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontFamily: DP.serif, fontSize: 23,
                  fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontSize: 13, height: 1.3),
            ),
          ]),
        ]),
      );
}

class _AuthWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, size.height - 36)
    ..cubicTo(size.width * .28, size.height - 78, size.width * .66,
        size.height - 5, size.width, size.height - 48)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class AuthTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  const AuthTitle(this.title, this.subtitle, {super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: DP.serif, fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.dp.muted, fontSize: 14)),
        const SizedBox(height: 22),
      ]);
}
