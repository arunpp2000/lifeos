import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../domain/reminder_scheduler.dart';
import '../services/native_bridge.dart';
import '../services/notification_service.dart';
import '../services/secure_storage_service.dart';
import '../utils/date_utils.dart';

/// Overridden in `bootstrap.dart` with the opened database.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// Whether Firebase initialized successfully (false = local-only mode).
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// Overridden in `bootstrap.dart` with an initialized instance.
final notificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => throw UnimplementedError('notificationServiceProvider must be overridden'),
);

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ref.watch(notificationServiceProvider),
);

final nativeBridgeProvider = Provider<NativeBridge>((ref) => NativeBridge());

final secureStorageProvider = Provider<SecureStorageService>((ref) => SecureStorageService());

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 90),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});

/// The current calendar day. Rolls over at midnight and when the app resumes,
/// so every "today" query refreshes automatically.
class DayController extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    _scheduleRollover();
    return Dates.today();
  }

  void _scheduleRollover() {
    _timer?.cancel();
    final now = DateTime.now();
    final midnight = Dates.addDays(Dates.dateOnly(now), 1);
    _timer = Timer(midnight.difference(now) + const Duration(seconds: 1), () {
      state = Dates.today();
      _scheduleRollover();
    });
  }

  void refresh() {
    final today = Dates.today();
    if (today != state) state = today;
    _scheduleRollover();
  }
}

final currentDayProvider = NotifierProvider<DayController, DateTime>(DayController.new);
