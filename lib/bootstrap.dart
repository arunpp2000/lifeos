import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/providers/core_providers.dart';
import 'core/services/background_service.dart';
import 'core/services/firebase_init.dart';
import 'core/services/notification_service.dart';
import 'core/utils/formatters.dart';
import 'features/settings/data/preferences_repository.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/settings/presentation/settings_controller.dart';

/// Opens local storage and services, then starts the app.
/// Nothing here blocks on the network: LifeOS is offline-first.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    // Hook a crash reporter (e.g. Firebase Crashlytics) in here.
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught error: $error\n$stack');
    return true;
  };

  final firebaseReady = await initFirebase();

  final db = AppDatabase();
  final settings = AppSettings.fromMap(
    await PreferencesRepository(db).readAll(),
    defaultCurrency: MoneyFormatter.defaultCurrencyForLocale(kIsWeb ? 'en_US' : Platform.localeName),
  );

  final notifications = LocalNotificationService();
  try {
    await notifications.init();
  } catch (e) {
    debugPrint('Notifications unavailable: $e');
  }
  unawaited(BackgroundService.initialize());

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        notificationServiceProvider.overrideWithValue(notifications),
        initialSettingsProvider.overrideWithValue(settings),
      ],
      child: const LifeOSApp(),
    ),
  );
}
