import 'package:flutter/material.dart';

import 'give_coming_soon_screen.dart';
import 'give_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'saved_screen.dart';

/// Set to true once Paystack / bank-transfer giving is configured.
const _givingEnabled = false;

/// Native bottom navigation for the four member areas.
class MemberShell extends StatefulWidget {
  const MemberShell({super.key});

  @override
  State<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends State<MemberShell> {
  int _index = 0;
  final _saved = GlobalKey<SavedScreenState>();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF4F8FD),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Scaffold(
            body: IndexedStack(index: _index, children: [
              HomeScreen(
                active: _index == 0,
                onNavigate: _navigateTo,
              ),
              SavedScreen(key: _saved, onBack: () => _navigateTo(0)),
              if (_givingEnabled)
                GiveScreen(onBack: () => _navigateTo(0))
              else
                GiveComingSoonScreen(onBack: () => _navigateTo(0)),
              ProfileScreen(onBack: () => _navigateTo(0)),
            ]),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _navigateTo,
              destinations: [
                const NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Today'),
                const NavigationDestination(
                    icon: Icon(Icons.star_border_rounded),
                    selectedIcon: Icon(Icons.star_rounded),
                    label: 'Saved'),
                // Faded until online giving is configured.
                Opacity(
                  opacity: _givingEnabled ? 1 : .4,
                  child: const NavigationDestination(
                      icon: Icon(Icons.favorite_border_rounded),
                      selectedIcon: Icon(Icons.favorite_rounded),
                      label: 'Give'),
                ),
                const NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Profile'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _navigateTo(int index) {
    setState(() => _index = index);
    if (index == 1) _saved.currentState?.load();
  }
}
