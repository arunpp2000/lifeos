import 'package:flutter/material.dart';

/// Icons are stored by key (not code point) so release builds can tree-shake
/// the icon font safely.
abstract final class IconRegistry {
  static const Map<String, IconData> icons = {
    'folder': Icons.folder_rounded,
    'person': Icons.person_rounded,
    'work': Icons.work_rounded,
    'health': Icons.favorite_rounded,
    'school': Icons.school_rounded,
    'money': Icons.account_balance_wallet_rounded,
    'home': Icons.home_rounded,
    'star': Icons.star_rounded,
    'bolt': Icons.bolt_rounded,
    'water': Icons.water_drop_rounded,
    'run': Icons.directions_run_rounded,
    'book': Icons.menu_book_rounded,
    'meditate': Icons.self_improvement_rounded,
    'sleep': Icons.bedtime_rounded,
    'food': Icons.restaurant_rounded,
    'code': Icons.code_rounded,
    'music': Icons.music_note_rounded,
    'phone': Icons.smartphone_rounded,
    'smoke': Icons.smoke_free_rounded,
    'sugar': Icons.icecream_rounded,
    'coffee': Icons.coffee_rounded,
    'walk': Icons.directions_walk_rounded,
    'brush': Icons.brush_rounded,
    'language': Icons.translate_rounded,
    'pill': Icons.medication_rounded,
    'heart': Icons.monitor_heart_rounded,
    'sun': Icons.wb_sunny_rounded,
    'game': Icons.sports_esports_rounded,
  };

  static IconData of(String? key) => icons[key] ?? Icons.circle_rounded;

  static const habitChoices = <String>[
    'water', 'run', 'book', 'meditate', 'sleep', 'food', 'code', 'walk',
    'language', 'brush', 'music', 'sun', 'phone', 'smoke', 'sugar', 'coffee',
    'game', 'heart',
  ];

  static const categoryChoices = <String>[
    'folder', 'person', 'work', 'health', 'school', 'money', 'home', 'star',
    'bolt', 'code',
  ];
}
