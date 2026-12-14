import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/focus/data/drift_focus_repository.dart';
import '../../features/focus/domain/focus_session.dart';
import '../../features/habits/data/drift_habit_repository.dart';
import '../../features/habits/domain/habit.dart';
import '../../features/insights/domain/insights.dart';
import '../../features/medicine/data/drift_medicine_repository.dart';
import '../../features/medicine/domain/medicine.dart';
import '../../features/settings/data/preferences_repository.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/sync/data/sync_service.dart';
import '../../features/tasks/data/drift_task_repository.dart';
import '../../features/tasks/domain/task_logic.dart';
import '../database/app_database.dart';
import '../domain/reminder_scheduler.dart';
import '../utils/date_utils.dart';
import '../utils/formatters.dart';
import '../utils/ids.dart';
import 'firebase_init.dart';
import 'notification_service.dart';

const _periodicTask = 'lifeos.periodic';

/// Entry point for WorkManager's background isolate.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      DartPluginRegistrant.ensureInitialized();
      await BackgroundJobs.run();
    } catch (e, st) {
      debugPrint('Background job failed: $e\n$st');
    }
    return true;
  });
}

abstract final class BackgroundService {
  /// Registers the hourly maintenance job (Android only).
  static Future<void> initialize() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await Workmanager().initialize(callbackDispatcher);
      await Workmanager().registerPeriodicTask(
        _periodicTask,
        _periodicTask,
        frequency: const Duration(hours: 1),
      );
    } catch (e) {
      debugPrint('WorkManager unavailable: $e');
    }
  }
}

/// Work done periodically in the background:
/// 1. stop reminders for medicine courses that ended,
/// 2. post the evening review notification,
/// 3. sync with the cloud when signed in.
abstract final class BackgroundJobs {
  static Future<void> run() async {
    final db = AppDatabase();
    try {
      final prefs = PreferencesRepository(db);
      final settings = AppSettings.fromMap(await prefs.readAll());
      final notifications = LocalNotificationService();
      await notifications.init();

      await MedicineUseCases(DriftMedicineRepository(db), notifications).cleanupEndedCourses();
      await _eveningReview(db, prefs, settings, notifications);

      if (await initFirebase()) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          await SyncService(db, FirebaseFirestore.instance, prefs).sync(user.uid);
        }
      }
    } finally {
      await db.close();
    }
  }

  static Future<void> _eveningReview(
    AppDatabase db,
    PreferencesRepository prefs,
    AppSettings settings,
    ReminderScheduler notifications,
  ) async {
    if (!settings.dailyReviewEnabled || !settings.notificationsEnabled) return;
    final now = DateTime.now();
    if (now.hour < 20 || now.hour >= 23) return;
    final todayKey = Dates.dayKey(now);
    if (await prefs.read(PrefKeys.dailyReviewShownOn) == todayKey) return;

    final today = Dates.today();
    final range = DateRange.day(today);
    final tasks = await DriftTaskRepository(db).watchTasks().first;
    final (tasksDone, tasksTotal) = TaskQueries.completionOn(tasks, today);
    final focus = FocusStats.totalMinutes(await DriftFocusRepository(db).getBetween(range.start, range.end));

    final habitRepo = DriftHabitRepository(db);
    final habits = await habitRepo.watchHabits().first;
    final logs = await habitRepo.watchLogs().first;
    final index = <String, Map<String, int>>{};
    for (final l in logs) {
      (index[l.habitId] ??= <String, int>{})[Dates.dayKey(l.day)] = l.completions;
    }
    final (habitsDone, habitsTotal) = HabitCalculator.completionOn(habits, index, today);

    final score = ProductivityCalculator.score(
      tasksDone: tasksDone,
      tasksTotal: tasksTotal,
      focusMinutes: focus,
      focusGoalMinutes: settings.focusGoalMinutes,
      habitsDone: habitsDone,
      habitsTotal: habitsTotal,
    );

    await notifications.showNow(
      id: Ids.notificationId('evening-review'),
      title: 'Your day: $score/100 · ${ProductivityCalculator.label(score)}',
      body: '$tasksDone/$tasksTotal tasks · ${Fmt.minutes(focus)} focus · $habitsDone/$habitsTotal habits. '
          'Tap to plan tomorrow.',
      channel: ReminderChannel.summary,
      payload: '/tasks',
    );
    await prefs.write(PrefKeys.dailyReviewShownOn, todayKey);
  }
}
