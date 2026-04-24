import 'package:flutter/material.dart';

// BanDashi Design System Colors
class BanDashiColors {
  // Primary Colors
  static const Color cream = Color(0xFFFDFDFD);
  static const Color yellow = Color(0xFFFFD770);
  static const Color yellowDark = Color(0xFFFFC94D);
  static const Color yellowBrand = Color(0xFF8B6914);

  // Text Colors
  static const Color textPrimary = Color(0xFF2D3436);
  static const Color textSecondary = Color(0xFF636E72);
  static const Color textLight = Color(0xFF95A5A6);

  // Status Colors
  static const Color statusReported = Color(0xFFFFD770);
  static const Color statusInProgress = Color(0xFF1976D2);
  static const Color statusResolved = Color(0xFF43A047);
  static const Color statusCancelled = Color(0xFFE53935);

  // Status Badge Backgrounds
  static const Color statusReportedBg = Color(0xFFFFF4E6);
  static const Color statusInProgressBg = Color(0xFFE3F2FD);
  static const Color statusResolvedBg = Color(0xFFE8F5E9);
  static const Color statusCancelledBg = Color(0xFFFFEBEE);

  // Neutral
  static const Color white = Colors.white;
  static const Color shadowColor = Colors.black;
  static const Color divider = Color(0xFFF5F5F5);
}

// BanDashi Design System Shadows
class BanDashiShadows {
  static List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Colors.black.withOpacity(0.04),
      blurRadius: 12,
      offset: const Offset(0, 3),
    ),
  ];

  static List<BoxShadow> smallShadow = [
    BoxShadow(
      color: Colors.black.withOpacity(0.02),
      blurRadius: 4,
      offset: const Offset(0, 1),
    ),
  ];
}

// BanDashi Design System Radius
class BanDashiRadius {
  static const double card = 20;
  static const double button = 12;
  static const double small = 8;
}

// BanDashi Design System Spacing
class BanDashiSpacing {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}
