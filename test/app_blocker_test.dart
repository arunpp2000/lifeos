import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/features/app_blocker/domain/app_block_rule.dart';

void main() {
  group('AppBlockRule schedule evaluation', () {
    test('allowOnlyInWindow allows app only inside start..end on scheduled days', () {
      final rule = AppBlockRule(
        id: '1',
        packageName: 'com.instagram.android',
        appName: 'Instagram',
        startMinutes: 18 * 60, // 6:00 PM
        endMinutes: 20 * 60, // 8:00 PM
        weekdays: AppBlockRule.everyDayMask,
        mode: AppBlockMode.allowOnlyInWindow,
        createdAt: DateTime(2026, 12, 14),
      );

      // Inside window: 6:30 PM -> NOT blocked
      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 18, 30)), isFalse);
      // Exactly at start: 6:00 PM -> NOT blocked
      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 18, 0)), isFalse);
      // Exactly at end: 8:00 PM -> blocked
      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 20, 0)), isTrue);
      // Outside window: 2:00 PM -> blocked
      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 14, 0)), isTrue);
    });

    test('weekends mask allows only on Saturday and Sunday during window', () {
      final rule = AppBlockRule(
        id: '2',
        packageName: 'com.instagram.android',
        appName: 'Instagram',
        startMinutes: 10 * 60,
        endMinutes: 12 * 60,
        weekdays: AppBlockRule.weekendsMask,
        mode: AppBlockMode.allowOnlyInWindow,
        createdAt: DateTime(2026, 12, 14),
      );

      // 2026-12-14 is Monday -> blocked even at 11:00 AM
      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 11, 0)), isTrue);
      // 2026-12-19 is Saturday -> allowed at 11:00 AM, blocked at 1:00 PM
      expect(rule.isBlockedAt(DateTime(2026, 12, 19, 11, 0)), isFalse);
      expect(rule.isBlockedAt(DateTime(2026, 12, 19, 13, 0)), isTrue);
      // 2026-12-20 is Sunday -> allowed at 11:00 AM
      expect(rule.isBlockedAt(DateTime(2026, 12, 20, 11, 0)), isFalse);
      expect(rule.scheduleLabel, 'Weekends');
    });

    test('single day mask and blockInWindow mode', () {
      // Bit 2 = Wednesday (1 << 2 = 4)
      final rule = AppBlockRule(
        id: '3',
        packageName: 'com.google.android.youtube',
        appName: 'YouTube',
        startMinutes: 9 * 60,
        endMinutes: 17 * 60,
        weekdays: 4,
        mode: AppBlockMode.blockInWindow,
        createdAt: DateTime(2026, 12, 14),
      );

      expect(rule.scheduleLabel, 'Wed');
      // 2026-12-16 is Wednesday -> blocked during 9am-5pm, allowed at 6pm
      expect(rule.isBlockedAt(DateTime(2026, 12, 16, 10, 0)), isTrue);
      expect(rule.isBlockedAt(DateTime(2026, 12, 16, 18, 0)), isFalse);
      // 2026-12-17 is Thursday -> allowed
      expect(rule.isBlockedAt(DateTime(2026, 12, 17, 10, 0)), isFalse);
    });

    test('overnight window handles midnight boundary', () {
      final rule = AppBlockRule(
        id: '4',
        packageName: 'com.instagram.android',
        appName: 'Instagram',
        startMinutes: 22 * 60,
        endMinutes: 6 * 60,
        weekdays: 1, // Monday only
        mode: AppBlockMode.blockInWindow,
        createdAt: DateTime(2026, 12, 14),
      );

      // Monday 23:00 -> blocked
      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 23, 0)), isTrue);
      // Tuesday 05:30 (spillover from Monday night) -> blocked
      expect(rule.isBlockedAt(DateTime(2026, 12, 15, 5, 30)), isTrue);
      // Tuesday 06:30 -> allowed
      expect(rule.isBlockedAt(DateTime(2026, 12, 15, 6, 30)), isFalse);
    });

    test('disabled rule never blocks and JSON round-trip preserves fields', () {
      final rule = AppBlockRule(
        id: '5',
        packageName: 'com.instagram.android',
        appName: 'Instagram',
        startMinutes: 540,
        endMinutes: 1080,
        weekdays: AppBlockRule.weekdaysMask,
        mode: AppBlockMode.allowOnlyInWindow,
        enabled: false,
        createdAt: DateTime(2026, 12, 14, 12, 0),
      );

      expect(rule.isBlockedAt(DateTime(2026, 12, 14, 21, 0)), isFalse);

      final encoded = AppBlockRule.encodeList([rule]);
      final decoded = AppBlockRule.decodeList(encoded);
      expect(decoded, hasLength(1));
      expect(decoded.first.packageName, 'com.instagram.android');
      expect(decoded.first.startMinutes, 540);
      expect(decoded.first.endMinutes, 1080);
      expect(decoded.first.weekdays, AppBlockRule.weekdaysMask);
      expect(decoded.first.mode, AppBlockMode.allowOnlyInWindow);
      expect(decoded.first.enabled, isFalse);
    });
  });
}
