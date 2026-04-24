import 'package:flutter/material.dart';
import '../utils/design_system.dart';

class Sidebar extends StatelessWidget {
  final String currentRoute;
  final VoidCallback onLogout;

  const Sidebar({
    super.key,
    required this.currentRoute,
    required this.onLogout,
  });

  void _navigateTo(BuildContext context, String route) {
    if (currentRoute != route) {
      Navigator.pushReplacementNamed(context, route);
    }
  }

  Widget _buildSidebarItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String route,
    required bool isActive,
    bool isLogout = false,
  }) {
    if (isActive) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: BanDashiColors.yellow,
          borderRadius: BorderRadius.circular(BanDashiRadius.button),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {},
            borderRadius: BorderRadius.circular(BanDashiRadius.button),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(icon, color: BanDashiColors.yellowBrand, size: 24),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLogout ? onLogout : () => _navigateTo(context, route),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(
            icon,
            color: isLogout ? const Color(0xFFE53935) : BanDashiColors.textSecondary,
            size: 24,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100,
      decoration: BoxDecoration(
        color: BanDashiColors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              children: [
                Image.asset(
                  'images/traffic_logo.png',
                  width: 40,
                  height: 40,
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),
          Divider(color: Colors.grey[200], height: 1),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12.0),
              child: Column(
                children: [
                  _buildSidebarItem(
                    context: context,
                    icon: Icons.dashboard,
                    label: 'Dashboard',
                    route: '/dashboard',
                    isActive: currentRoute == '/dashboard',
                  ),
                  _buildSidebarItem(
                    context: context,
                    icon: Icons.person,
                    label: 'Account',
                    route: '/my_account',
                    isActive: currentRoute == '/my_account',
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: _buildSidebarItem(
              context: context,
              icon: Icons.logout,
              label: 'Logout',
              route: '',
              isActive: false,
              isLogout: true,
            ),
          ),
        ],
      ),
    );
  }
}
