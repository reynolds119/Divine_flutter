import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// Administrators keep using the web portal (/admin). The mobile app is for members.
class AdminNoticeScreen extends StatelessWidget {
  const AdminNoticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final hasWeb = AppConfig.webAppUrl.isNotEmpty;
    return AuthScaffold(children: [
      const AuthTitle('Administrator account',
          'The admin tools (scriptures, sign-ups, verse assignment, donations) live in the web portal.'),
      if (hasWeb) ...[
        DPButton('Open administrator portal',
            onPressed: () => launchUrl(
                Uri.parse(
                    '${AppConfig.webAppUrl.replaceAll(RegExp(r'/$'), '')}/admin'),
                mode: LaunchMode.externalApplication)),
        const SizedBox(height: 10),
      ],
      DPButton('LOGOUT',
          style: BtnStyle.ghost, onPressed: () => session.signOut()),
    ]);
  }
}
