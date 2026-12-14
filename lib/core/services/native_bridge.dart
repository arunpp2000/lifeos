import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppUsage {
  const AppUsage({required this.packageName, required this.appName, required this.minutes});

  final String packageName;
  final String appName;
  final int minutes;
}

class ScreenTimeReport {
  const ScreenTimeReport({required this.granted, required this.totalMinutes, required this.apps});

  const ScreenTimeReport.unavailable() : this(granted: false, totalMinutes: 0, apps: const []);

  final bool granted;
  final int totalMinutes;
  final List<AppUsage> apps;
}

/// Dart side of the Kotlin MethodChannel in `MainActivity.kt`.
/// Provides digital-wellbeing data (UsageStatsManager) and Do Not Disturb
/// control during focus sessions. All calls are no-ops off Android.
class NativeBridge {
  NativeBridge([MethodChannel? channel])
      : _channel = channel ?? const MethodChannel('com.lifeos/native');

  final MethodChannel _channel;

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('NativeBridge.$method failed: ${e.message}');
      return null;
    }
  }

  Future<bool> hasUsageAccess() async => await _invoke<bool>('hasUsageAccess') ?? false;

  Future<void> openUsageAccessSettings() => _invoke<bool>('openUsageAccessSettings');

  Future<ScreenTimeReport> todayScreenTime() async {
    final raw = await _invoke<Map<Object?, Object?>>('getTodayUsage');
    if (raw == null) return const ScreenTimeReport.unavailable();
    final apps = (raw['apps'] as List<Object?>? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map((m) => AppUsage(
              packageName: m['packageName'] as String? ?? '',
              appName: m['appName'] as String? ?? '',
              minutes: (m['minutes'] as num?)?.toInt() ?? 0,
            ))
        .toList();
    return ScreenTimeReport(
      granted: raw['granted'] as bool? ?? false,
      totalMinutes: (raw['totalMinutes'] as num?)?.toInt() ?? 0,
      apps: apps,
    );
  }

  Future<bool> hasDndAccess() async => await _invoke<bool>('hasDndAccess') ?? false;

  Future<void> openDndSettings() => _invoke<bool>('openDndSettings');

  /// Returns true if the interruption filter was changed.
  Future<bool> setDoNotDisturb(bool enabled) async =>
      await _invoke<bool>('setDnd', {'enabled': enabled}) ?? false;
}
