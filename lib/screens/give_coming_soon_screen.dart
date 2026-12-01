import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/top_header.dart';

/// Placeholder shown on the Give tab until online giving is configured.
/// Swap back to [GiveScreen] in shell.dart (`_givingEnabled = true`) once it is.
class GiveComingSoonScreen extends StatelessWidget {
  final VoidCallback? onBack;
  const GiveComingSoonScreen({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    return Column(children: [
      TopHeader(caption: 'Divine Passport', title: 'Give', onBack: onBack),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: DP.gold.withValues(alpha: .14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.volunteer_activism_outlined,
                    size: 40, color: DP.gold),
              ),
              const SizedBox(height: 22),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: DP.navy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('COMING SOON',
                    style: TextStyle(
                        color: DP.goldLight,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6)),
              ),
              const SizedBox(height: 16),
              Text('Online giving is on its way',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: c.text,
                      fontFamily: DP.serif,
                      fontSize: 24,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(
                'Soon you will be able to support the ministry right here in the app. '
                'Thank you for your patience and generosity.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 22),
              Text('“God loves a cheerful giver.”',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: c.text,
                      fontFamily: DP.serif,
                      fontStyle: FontStyle.italic,
                      fontSize: 17,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('2 CORINTHIANS 9:7',
                  style: TextStyle(
                      color: DP.gold,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2)),
              const SizedBox(height: 28),
              LinkButton('Back to Today', onPressed: onBack),
            ]),
          ),
        ),
      ),
    ]);
  }
}
