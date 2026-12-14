import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminder_scheduler.dart';

/// [ReminderScheduler] backed by flutter_local_notifications.
class LocalNotificationService implements ReminderScheduler {
  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<String>.broadcast();
  bool _initialized = false;
  String? _launchPayload;

  /// Payloads of notifications the user tapped (e.g. "/medicine").
  Stream<String> get taps => _taps.stream;

  /// Payload of the notification that launched the app, consumed once.
  String? takeLaunchPayload() {
    final p = _launchPayload;
    _launchPayload = null;
    return p;
  }

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      debugPrint('Timezone lookup failed, using UTC: $e');
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) _taps.add(payload);
      },
    );

    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _launchPayload = launch!.notificationResponse?.payload;
    }

    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      for (final c in ReminderChannel.values) {
        await android?.createNotificationChannel(
          AndroidNotificationChannel(
            c.id,
            c.title,
            description: c.description,
            importance: c == ReminderChannel.summary ? Importance.defaultImportance : Importance.high,
          ),
        );
      }
    }
    _initialized = true;
  }

  /// Asks the OS for notification permission (Android 13+, iOS).
  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    }
    return false;
  }

  Future<bool> areEnabled() async {
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? false;
    }
    return true;
  }

  NotificationDetails _details(ReminderChannel channel) {
    final high = channel != ReminderChannel.summary;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.title,
        channelDescription: channel.description,
        importance: high ? Importance.high : Importance.defaultImportance,
        priority: high ? Priority.high : Priority.defaultPriority,
        category: channel == ReminderChannel.medicine
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
      ),
      iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
  }

  tz.TZDateTime _next(int minuteOfDay, {int? weekday}) {
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, minuteOfDay ~/ 60, minuteOfDay % 60);
    if (weekday != null) {
      while (t.weekday != weekday) {
        t = t.add(const Duration(days: 1));
      }
    }
    if (!t.isAfter(now)) t = t.add(Duration(days: weekday == null ? 1 : 7));
    return t;
  }

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required ReminderChannel channel,
    String? payload,
  }) async {
    if (!when.isAfter(DateTime.now())) return;
    await _guard(() => _plugin.zonedSchedule(
          id,
          title,
          body,
          tz.TZDateTime.from(when, tz.local),
          _details(channel),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        ));
  }

  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int minuteOfDay,
    required ReminderChannel channel,
    String? payload,
  }) async {
    await _guard(() => _plugin.zonedSchedule(
          id,
          title,
          body,
          _next(minuteOfDay),
          _details(channel),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: payload,
        ));
  }

  @override
  Future<void> scheduleWeekly({
    required int id,
    required String title,
    required String body,
    required int weekday,
    required int minuteOfDay,
    required ReminderChannel channel,
    String? payload,
  }) async {
    await _guard(() => _plugin.zonedSchedule(
          id,
          title,
          body,
          _next(minuteOfDay, weekday: weekday),
          _details(channel),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          payload: payload,
        ));
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required ReminderChannel channel,
    String? payload,
  }) async {
    await _guard(() => _plugin.show(id, title, body, _details(channel), payload: payload));
  }

  @override
  Future<void> cancel(int id) => _guard(() => _plugin.cancel(id));

  Future<void> cancelAll() => _guard(_plugin.cancelAll);

  /// Notification failures must never break a user action (e.g. saving a task).
  Future<void> _guard(Future<void> Function() action) async {
    if (!_initialized) return;
    try {
      await action();
    } catch (e, st) {
      debugPrint('Notification error: $e\n$st');
    }
  }
}

/// No-op scheduler for tests and unsupported platforms.
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> scheduleDaily({required int id, required String title, required String body, required int minuteOfDay, required ReminderChannel channel, String? payload}) async {}

  @override
  Future<void> scheduleOnce({required int id, required String title, required String body, required DateTime when, required ReminderChannel channel, String? payload}) async {}

  @override
  Future<void> scheduleWeekly({required int id, required String title, required String body, required int weekday, required int minuteOfDay, required ReminderChannel channel, String? payload}) async {}

  @override
  Future<void> showNow({required int id, required String title, required String body, required ReminderChannel channel, String? payload}) async {}
}
