import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/core_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/states.dart';
import 'features/auth/domain/auth_repository.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/focus/presentation/focus_timer_controller.dart';
import 'features/lock/app_lock.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/sync/presentation/sync_controller.dart';

class LifeOSApp extends ConsumerStatefulWidget {
  const LifeOSApp({super.key});

  @override
  ConsumerState<LifeOSApp> createState() => _LifeOSAppState();
}

class _LifeOSAppState extends ConsumerState<LifeOSApp> with WidgetsBindingObserver {
  StreamSubscription<String>? _notificationTaps;
  DateTime? _lastAutoSync;

  static const _autoSyncInterval = Duration(minutes: 15);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final notifications = ref.read(notificationServiceProvider);
    _notificationTaps = notifications.taps.listen(_openPayload);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final launch = notifications.takeLaunchPayload();
      if (launch != null) _openPayload(launch);
      _autoSync(force: true);
    });
  }

  @override
  void dispose() {
    _notificationTaps?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Notification payloads are app routes, e.g. "/medicine".
  void _openPayload(String payload) {
    final router = ref.read(routerProvider);
    final path = Uri.tryParse(payload)?.path ?? '';
    if (path.isEmpty) return;
    if (shellPaths.contains(path)) {
      router.go(payload);
    } else {
      router.push(payload);
    }
  }

  void _autoSync({bool force = false}) {
    if (ref.read(authRepositoryProvider).currentUser == null) return;
    final last = _lastAutoSync;
    if (!force && last != null && DateTime.now().difference(last) < _autoSyncInterval) return;
    _lastAutoSync = DateTime.now();
    ref.read(syncControllerProvider.notifier).syncNow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        ref.read(appLockProvider.notifier).onBackgrounded();
      case AppLifecycleState.resumed:
        ref.read(currentDayProvider.notifier).refresh();
        ref.read(focusTimerProvider.notifier).tick();
        ref.read(appLockProvider.notifier).onResumed();
        _autoSync();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  ThemeMode _themeMode(AppThemeMode m) => switch (m) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.light => ThemeMode.light,
      };

  @override
  Widget build(BuildContext context) {
    // Sync right after the user signs in on this device.
    ref.listen<AsyncValue<AppUser?>>(authStateProvider, (previous, next) {
      final before = previous?.dataOrNull;
      final after = next.dataOrNull;
      if (after != null && before?.uid != after.uid) _autoSync(force: true);
    });

    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));

    return MaterialApp.router(
      title: 'LifeOS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode(themeMode),
      routerConfig: router,
      builder: (context, child) => AppLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
