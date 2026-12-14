import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';

enum AppBlockMode {
  /// The app can ONLY be opened inside the scheduled time window on selected days.
  allowOnlyInWindow,

  /// The app is blocked during the scheduled time window on selected days.
  blockInWindow;

  bool get isAllowOnly => this == AppBlockMode.allowOnlyInWindow;
}

class AppBlockRule {
  const AppBlockRule({
    required this.id,
    required this.packageName,
    required this.appName,
    required this.startMinutes,
    required this.endMinutes,
    this.weekdays = everyDayMask,
    this.mode = AppBlockMode.allowOnlyInWindow,
    this.enabled = true,
    required this.createdAt,
  });

  static const everyDayMask = 127;
  static const weekdaysMask = 31;
  static const weekendsMask = 96;

  final String id;
  final String packageName;
  final String appName;

  /// Minutes after midnight (0..1439).
  final int startMinutes;

  /// Minutes after midnight (0..1439).
  final int endMinutes;

  /// Bitmask where bit 0 = Monday … bit 6 = Sunday.
  final int weekdays;

  final AppBlockMode mode;
  final bool enabled;
  final DateTime createdAt;

  TimeOfDay get startTime => TimeOfDay(hour: startMinutes ~/ 60, minute: startMinutes % 60);
  TimeOfDay get endTime => TimeOfDay(hour: endMinutes ~/ 60, minute: endMinutes % 60);

  bool get isEveryDay => weekdays == everyDayMask;

  bool isScheduledOnWeekday(int weekday) => (weekdays & (1 << (weekday - 1))) != 0;

  bool isWindowActiveAt(DateTime now) {
    final nowMinutes = now.hour * 60 + now.minute;
    final todayBit = now.weekday - 1; // Mon=0 .. Sun=6
    final yesterdayBit = (todayBit + 6) % 7;

    if (startMinutes == endMinutes) {
      return (weekdays & (1 << todayBit)) != 0;
    }
    if (startMinutes < endMinutes) {
      return (weekdays & (1 << todayBit)) != 0 &&
          nowMinutes >= startMinutes &&
          nowMinutes < endMinutes;
    }
    // Overnight window (e.g. 22:00 – 06:00).
    return ((weekdays & (1 << todayBit)) != 0 && nowMinutes >= startMinutes) ||
        ((weekdays & (1 << yesterdayBit)) != 0 && nowMinutes < endMinutes);
  }

  bool isBlockedAt(DateTime now) {
    if (!enabled) return false;
    final active = isWindowActiveAt(now);
    return mode.isAllowOnly ? !active : active;
  }

  String get scheduleLabel {
    if (weekdays == everyDayMask) return 'Every day';
    if (weekdays == weekdaysMask) return 'Weekdays';
    if (weekdays == weekendsMask) return 'Weekends';
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final selected = [
      for (var i = 0; i < 7; i++)
        if ((weekdays & (1 << i)) != 0) names[i],
    ];
    return selected.isEmpty ? 'No days' : selected.join(', ');
  }

  String get timeRangeLabel {
    final base = DateTime(2026, 1, 1);
    final startDt = base.add(Duration(minutes: startMinutes));
    final endDt = base.add(Duration(minutes: endMinutes));
    return '${Fmt.time(startDt)} – ${Fmt.time(endDt)}';
  }

  String get summaryLabel =>
      '${mode.isAllowOnly ? 'Allowed only' : 'Blocked'} · $timeRangeLabel · $scheduleLabel';

  AppBlockRule copyWith({
    String? id,
    String? packageName,
    String? appName,
    int? startMinutes,
    int? endMinutes,
    int? weekdays,
    AppBlockMode? mode,
    bool? enabled,
    DateTime? createdAt,
  }) {
    return AppBlockRule(
      id: id ?? this.id,
      packageName: packageName ?? this.packageName,
      appName: appName ?? this.appName,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      weekdays: weekdays ?? this.weekdays,
      mode: mode ?? this.mode,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'packageName': packageName,
        'appName': appName,
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
        'weekdays': weekdays,
        'allowOnlyInWindow': mode.isAllowOnly,
        'enabled': enabled,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppBlockRule.fromJson(Map<String, dynamic> map) {
    return AppBlockRule(
      id: map['id'] as String? ?? '',
      packageName: map['packageName'] as String? ?? '',
      appName: map['appName'] as String? ?? '',
      startMinutes: (map['startMinutes'] as num?)?.toInt() ?? 0,
      endMinutes: (map['endMinutes'] as num?)?.toInt() ?? 0,
      weekdays: (map['weekdays'] as num?)?.toInt() ?? everyDayMask,
      mode: (map['allowOnlyInWindow'] as bool? ?? true)
          ? AppBlockMode.allowOnlyInWindow
          : AppBlockMode.blockInWindow,
      enabled: map['enabled'] as bool? ?? true,
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  static String encodeList(List<AppBlockRule> rules) =>
      jsonEncode([for (final r in rules) r.toJson()]);

  static List<AppBlockRule> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AppBlockRule.fromJson)
          .where((r) => r.packageName.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
