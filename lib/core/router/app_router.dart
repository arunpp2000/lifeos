import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/app_blocker/presentation/app_blocker_screen.dart';
import '../../features/assistant/presentation/assistant_screen.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../features/focus/presentation/focus_screen.dart';
import '../../features/habits/presentation/habit_detail_screen.dart';
import '../../features/habits/presentation/habit_editor_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/health/presentation/health_screen.dart';
import '../../features/home/presentation/dashboard_settings_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/insights/presentation/insights_screen.dart';
import '../../features/medicine/presentation/medicine_editor_screen.dart';
import '../../features/medicine/presentation/medicine_screen.dart';
import '../../features/modules/module_placeholder_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/settings/presentation/settings_controller.dart';
import '../../features/tasks/presentation/task_editor_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../widgets/widgets.dart';
import 'routes.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Paths that live inside the bottom-navigation shell.
const shellPaths = {Routes.home, Routes.tasks, Routes.focus, Routes.insights, Routes.profile};

final routerProvider = Provider<GoRouter>((ref) {
  bool onboarded() => ref.read(settingsProvider).onboardingDone;

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: onboarded() ? Routes.home : Routes.onboarding,
    redirect: (context, state) {
      final atOnboarding = state.matchedLocation == Routes.onboarding;
      if (!onboarded() && !atOnboarding) return Routes.onboarding;
      if (onboarded() && atOnboarding) return Routes.home;
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: EmptyStateWidget(
        icon: Icons.explore_off_rounded,
        title: 'Page not found',
        message: state.uri.toString(),
        actionLabel: 'Go home',
        onAction: () => context.go(Routes.home),
      ),
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, __) => Routes.home),
      GoRoute(path: Routes.onboarding, builder: (_, __) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.home, builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.tasks, builder: (_, __) => const TasksScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.focus, builder: (_, __) => const FocusScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.insights, builder: (_, __) => const InsightsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.profile, builder: (_, __) => const ProfileScreen())]),
        ],
      ),
      GoRoute(
        path: Routes.taskEditor,
        builder: (_, s) => TaskEditorScreen(
          key: ValueKey(s.uri.toString()),
          taskId: s.uri.queryParameters['id'],
          initialDate: Routes.parseDayKey(s.uri.queryParameters['date']),
        ),
      ),
      GoRoute(path: Routes.habits, builder: (_, __) => const HabitsScreen()),
      GoRoute(
        path: Routes.habitEditor,
        builder: (_, s) => HabitEditorScreen(key: ValueKey(s.uri.toString()), habitId: s.uri.queryParameters['id']),
      ),
      GoRoute(
        path: Routes.habitDetail,
        builder: (_, s) => HabitDetailScreen(habitId: s.uri.queryParameters['id'] ?? ''),
      ),
      GoRoute(path: Routes.health, builder: (_, __) => const HealthScreen()),
      GoRoute(path: Routes.medicine, builder: (_, __) => const MedicineScreen()),
      GoRoute(
        path: Routes.medicineEditor,
        builder: (_, s) => MedicineEditorScreen(key: ValueKey(s.uri.toString()), medicineId: s.uri.queryParameters['id']),
      ),
      GoRoute(path: Routes.finance, builder: (_, __) => const FinanceScreen()),
      GoRoute(path: Routes.assistant, builder: (_, __) => const AssistantScreen()),
      GoRoute(path: Routes.diet, builder: (_, __) => ModulePlaceholderScreen.diet()),
      GoRoute(path: Routes.learning, builder: (_, __) => ModulePlaceholderScreen.learning()),
      GoRoute(path: Routes.dashboardSettings, builder: (_, __) => const DashboardSettingsScreen()),
      GoRoute(path: Routes.auth, builder: (_, __) => const AuthScreen()),
      GoRoute(path: Routes.appBlocker, builder: (_, __) => const AppBlockerScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Bottom navigation shell. [StatefulShellRoute.indexedStack] keeps each tab's
/// state (scroll position, filters, timers) alive while switching.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _items = [
    BottomNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    BottomNavItem(icon: Icons.check_circle_outline_rounded, activeIcon: Icons.check_circle_rounded, label: 'Tasks'),
    BottomNavItem(icon: Icons.timer_outlined, activeIcon: Icons.timer_rounded, label: 'Focus'),
    BottomNavItem(icon: Icons.insights_outlined, activeIcon: Icons.insights_rounded, label: 'Insights'),
    BottomNavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: CustomBottomNavigation(
        items: _items,
        currentIndex: shell.currentIndex,
        onTap: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}
