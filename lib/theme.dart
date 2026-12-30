import 'package:flutter/material.dart';

// Page Name: App Theme & Styles

class AppColors {
  static const Color primary = Color(0xFF1976D2); // blue
  static const Color secondary = Color(0xFF42A5F5); // lighter blue
  static const Color cardBackground = Color(0xFFF5F5F5); // light grey
  static const Color cardShadow = Colors.black26; // card shadow
  static const Color textPrimary = Colors.black87;
  static const Color textSecondary = Colors.black54;
}

class AppStyles {
  // Card style
  static BoxDecoration cardDecoration = BoxDecoration(
    color: AppColors.cardBackground.withOpacity(0.95), // slightly faded
    borderRadius: BorderRadius.circular(12),
    boxShadow: [
      BoxShadow(
        color: AppColors.cardShadow,
        blurRadius: 4,
        offset: const Offset(2, 2),
      ),
    ],
  );

  // Text styles
  static const TextStyle heading = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: AppColors.textPrimary,
  );

  static const TextStyle subHeading = TextStyle(
    fontSize: 14,
    color: AppColors.textSecondary,
  );
}
