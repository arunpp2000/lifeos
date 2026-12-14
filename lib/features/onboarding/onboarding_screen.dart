import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/core_providers.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../settings/presentation/settings_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  int _focusGoal = 120;
  int _waterGoal = 2500;
  bool _notifications = true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    if (_notifications) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    await ref.read(settingsProvider.notifier).save((s) => s.copyWith(
          userName: _name.text.trim(),
          focusGoalMinutes: _focusGoal,
          waterGoalMl: _waterGoal,
          notificationsEnabled: _notifications,
          onboardingDone: true,
        ));
    if (mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.violet]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.all_inclusive_rounded, color: Colors.white, size: 34),
            ),
            gap24,
            Text('Welcome to LifeOS', style: context.textTheme.displaySmall),
            gap12,
            Text(
              'One place for your tasks, focus, habits, health and money — private and offline-first.',
              style: context.textTheme.bodyLarge?.copyWith(color: p.textSecondary),
            ),
            gap32,
            CustomTextField(
              controller: _name,
              label: 'What should we call you?',
              hint: 'Your first name',
              textCapitalization: TextCapitalization.words,
            ),
            gap24,
            const FieldLabel('Daily focus goal'),
            PillSelector<int>(
              options: const [60, 120, 180, 240],
              selected: _focusGoal,
              labelOf: Fmt.minutes,
              colorOf: (_) => AppColors.focus,
              onChanged: (v) => setState(() => _focusGoal = v),
            ),
            gap24,
            const FieldLabel('Daily water goal'),
            PillSelector<int>(
              options: const [1500, 2000, 2500, 3000],
              selected: _waterGoal,
              labelOf: Fmt.ml,
              colorOf: (_) => AppColors.water,
              onChanged: (v) => setState(() => _waterGoal = v),
            ),
            gap24,
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reminders'),
                subtitle: const Text('Tasks, habits, medicine and focus alerts'),
                value: _notifications,
                onChanged: (v) => setState(() => _notifications = v),
              ),
            ),
            gap32,
            PrimaryButton(
              label: 'Get started',
              icon: Icons.arrow_forward_rounded,
              isLoading: _saving,
              onPressed: _finish,
            ),
            gap12,
            Text(
              'You can change all of this later in Profile.',
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
