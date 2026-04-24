import 'package:flutter/material.dart';
import '../utils/design_system.dart';
import 'sidebar.dart';

class MainLayout extends StatelessWidget {
  final Widget child;
  final String currentRoute;
  final VoidCallback onLogout;

  const MainLayout({
    super.key,
    required this.child,
    required this.currentRoute,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BanDashiColors.cream,
      body: Row(
        children: [
          Sidebar(
            currentRoute: currentRoute,
            onLogout: onLogout,
          ),
          Expanded(
            child: child,
          ),
        ],
      ),
    );
  }
}
