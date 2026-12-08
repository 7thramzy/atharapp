import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Shared application frame: secondary routes retain access to primary
/// navigation without duplicating a navigation bar in each feature screen.
class AthaarAppShell extends StatelessWidget {
  const AthaarAppShell({required this.child, required this.location, super.key});

  final Widget child;
  final String location;

  int get _selectedIndex {
    if (location == '/') return 0;
    if (location == '/quran' || location.startsWith('/quran/')) return 1;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: AthaarNavigationBar(selectedIndex: _selectedIndex),
    );
  }
}
