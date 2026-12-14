import 'package:flutter/material.dart';

/// Raw color tokens. Widgets should prefer [AppPalette] (via `context.palette`)
/// for anything that changes between light and dark mode.
abstract final class AppColors {
  // Brand
  static const primary = Color(0xFF6C7CFF);
  static const primaryDeep = Color(0xFF5563F0);
  static const violet = Color(0xFF9B7BFF);

  // Semantic
  static const success = Color(0xFF34D399);
  static const warning = Color(0xFFFBBF24);
  static const error = Color(0xFFF87171);
  static const info = Color(0xFF38BDF8);

  // Dark surfaces
  static const darkBackground = Color(0xFF0B0F17);
  static const darkSurface = Color(0xFF121826);
  static const darkSurfaceAlt = Color(0xFF1A2233);
  static const darkBorder = Color(0xFF222B3D);
  static const darkTextPrimary = Color(0xFFE8ECF4);
  static const darkTextSecondary = Color(0xFF9AA4B8);
  static const darkTextTertiary = Color(0xFF667085);

  // Light surfaces
  static const lightBackground = Color(0xFFF5F6FA);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceAlt = Color(0xFFEEF0F6);
  static const lightBorder = Color(0xFFE2E6EF);
  static const lightTextPrimary = Color(0xFF0F172A);
  static const lightTextSecondary = Color(0xFF475569);
  static const lightTextTertiary = Color(0xFF94A3B8);

  // Module accents
  static const tasks = Color(0xFF6C7CFF);
  static const focus = Color(0xFF9B7BFF);
  static const habits = Color(0xFF2DD4BF);
  static const health = Color(0xFF38BDF8);
  static const water = Color(0xFF60A5FA);
  static const workout = Color(0xFFFB923C);
  static const finance = Color(0xFFFBBF24);
  static const medicine = Color(0xFFF472B6);
  static const diet = Color(0xFF84CC16);
  static const learning = Color(0xFFA78BFA);
  static const assistant = Color(0xFF22D3EE);

  /// User-selectable colors for categories, habits, medicines.
  static const picker = <Color>[
    Color(0xFF6C7CFF),
    Color(0xFF9B7BFF),
    Color(0xFF2DD4BF),
    Color(0xFF38BDF8),
    Color(0xFF34D399),
    Color(0xFFFBBF24),
    Color(0xFFFB923C),
    Color(0xFFF472B6),
    Color(0xFFF87171),
    Color(0xFF94A3B8),
  ];

  /// Priority colors: low, medium, high, urgent.
  static const priority = <Color>[
    Color(0xFF94A3B8),
    Color(0xFF38BDF8),
    Color(0xFFFBBF24),
    Color(0xFFF87171),
  ];
}
