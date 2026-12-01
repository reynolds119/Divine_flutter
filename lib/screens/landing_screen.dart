import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// The splash page (index.html): logo, tagline, LOGIN / CREATE ACCOUNT.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const _Rise(
                    delay: 0,
                    child:
                        DPBrand(iconSize: 96, fontSize: 25, showName: false)),
                const SizedBox(height: 14),
                _Rise(
                  delay: 150,
                  child: Text.rich(
                    const TextSpan(children: [
                      TextSpan(text: 'DIVINE '),
                      TextSpan(
                          text: 'PASSPORT', style: TextStyle(color: DP.gold)),
                    ]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: DP.navy,
                        fontFamily: DP.serif, fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2),
                  ),
                ),
                const SizedBox(height: 14),
                _Rise(
                  delay: 300,
                  child: Text('A scripture made for you',
                      style: TextStyle(
                          color: DP.navy.withValues(alpha: .85),
                          fontStyle: FontStyle.italic,
                          fontFamily: DP.serif, fontSize: 16)),
                ),
                const SizedBox(height: 34),
                _Rise(
                  delay: 525,
                  child: Column(children: [
                    DPButton('LOGIN',
                        style: BtnStyle.primary,
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const LoginScreen()))),
                    const SizedBox(height: 12),
                    DPButton('CREATE ACCOUNT',
                        style: BtnStyle.ghost,
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const RegisterScreen()))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The `rise` keyframe: fade in while moving up 24px, staggered.
class _Rise extends StatelessWidget {
  final int delay;
  final Widget child;
  const _Rise({required this.delay, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 900 + delay),
        curve: Interval(delay / (900 + delay), 1, curve: Curves.easeOut),
        builder: (_, v, c) => Opacity(
            opacity: v,
            child:
                Transform.translate(offset: Offset(0, 24 * (1 - v)), child: c)),
        child: child,
      );
}
