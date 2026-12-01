import 'package:flutter/material.dart';

import '../theme.dart';

/// Compact inner-page header matching the member app's mobile navigation.
class TopHeader extends StatelessWidget {
  final String caption;
  final String title;
  final String? pill;
  final bool showLogo;
  final VoidCallback? onBack;

  const TopHeader({
    super.key,
    required this.caption,
    required this.title,
    this.pill,
    this.showLogo = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Color(0xFFE6EDF6))),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 52,
            child: Row(children: [
              SizedBox(
                width: 58,
                child: IconButton(
                  tooltip: 'Back to Today',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: DP.navy, size: 22),
                ),
              ),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: DP.navy,
                    fontFamily: DP.serif, fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 58),
            ]),
          ),
        ),
      );
}

/// Scrollable page body with a centered reading width on larger screens.
class PageBody extends StatelessWidget {
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  const PageBody({super.key, required this.children, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      primary: true,
      addRepaintBoundaries: true,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children),
          ),
        )
      ],
    );
    return Container(
      decoration: pageBackground(context),
      child: onRefresh == null
          ? list
          : RefreshIndicator(onRefresh: onRefresh!, child: list),
    );
  }
}
