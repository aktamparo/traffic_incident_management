//Althea Kristian T. Amparo

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/my_account_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://wkfbcdpsbjblsflcvcks.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6IndrZmJjZHBzYmpibHNmbGN2Y2tzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ5Njk0NjIsImV4cCI6MjA5MDU0NTQ2Mn0.cwhHe_g9EUvAVfUtSGUf3u_zZnI1CgDH-RjgF_l4OhA',
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Traffic Incident Management',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: _buildInitialScreen(),
      onGenerateRoute: (settings) {
        // Handle named routes with no animation
        Widget page;
        switch (settings.name) {
          case '/login':
            page = const LoginScreen();
            break;
          case '/dashboard':
            page = const DashboardScreen();
            break;
          case '/my_account':
            page = const MyAccountScreen();
            break;
          default:
            return null;
        }

        // Return route without animation
        return PageRouteBuilder(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        );
      },
    );
  }

  Widget _buildInitialScreen() {
    final user = Supabase.instance.client.auth.currentUser;
    return user != null ? const DashboardScreen() : const LoginScreen();
  }
}
