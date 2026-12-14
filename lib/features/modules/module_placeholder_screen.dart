import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';

/// Scaffold for modules planned for the next phase. Keeps navigation and the
/// design language complete while the feature is built out.
class ModulePlaceholderScreen extends StatelessWidget {
  const ModulePlaceholderScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    required this.tagline,
    required this.planned,
  });

  factory ModulePlaceholderScreen.diet() => const ModulePlaceholderScreen(
        title: 'Diet & nutrition',
        icon: Icons.restaurant_rounded,
        accent: AppColors.diet,
        tagline: 'Understand what you eat without obsessing over numbers.',
        planned: [
          'Meal log with quick-add favourites',
          'Calorie and macro overview with daily targets',
          'Meal planning and grocery list',
          'Links with water intake and workouts in Health',
        ],
      );

  factory ModulePlaceholderScreen.learning() => const ModulePlaceholderScreen(
        title: 'Learning & career',
        icon: Icons.school_rounded,
        accent: AppColors.learning,
        tagline: 'Turn long-term growth into daily progress.',
        planned: [
          'Courses, books and skills with progress tracking',
          'Study sessions powered by the Focus timer',
          'Career goals broken into milestones and tasks',
          'Reading list and notes',
        ],
      );

  final String title;
  final IconData icon;
  final Color accent;
  final String tagline;
  final List<String> planned;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                IconBadge(icon: icon, color: accent, size: 72),
                gap20,
                Text(title, style: context.textTheme.headlineSmall, textAlign: TextAlign.center),
                gap8,
                Text(
                  tagline,
                  style: context.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                  textAlign: TextAlign.center,
                ),
                gap16,
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text('Coming in the next release',
                      style: context.textTheme.labelMedium?.copyWith(color: accent)),
                ),
              ],
            ),
          ),
          gap24,
          const SectionHeader(title: 'What’s planned'),
          AppCard(
            child: Column(
              children: [
                for (final item in planned)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline_rounded, size: 20, color: accent),
                        gap12,
                        Expanded(child: Text(item, style: context.textTheme.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
