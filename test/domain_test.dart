import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/utils/date_utils.dart';
import 'package:lifeos/core/utils/formatters.dart';
import 'package:lifeos/core/utils/ids.dart';
import 'package:lifeos/features/habits/domain/habit.dart';
import 'package:lifeos/features/home/domain/dashboard_section.dart';
import 'package:lifeos/features/insights/domain/insights.dart';
import 'package:lifeos/features/medicine/domain/medicine.dart';
import 'package:lifeos/features/settings/domain/app_settings.dart';
import 'package:lifeos/features/tasks/domain/task.dart';
import 'package:lifeos/features/tasks/domain/task_logic.dart';

Task _task({
  String id = 't1',
  DateTime? due,
  bool done = false,
  DateTime? completedAt,
  Recurrence recurrence = Recurrence.none,
  DateTime? start,
  DateTime? reminder,
}) {
  final now = DateTime(2026, 1, 1);
  return Task(
    id: id,
    title: 'Task $id',
    dueDate: due,
    isCompleted: done,
    completedAt: completedAt,
    recurrence: recurrence,
    startTime: start,
    reminderAt: reminder,
    createdAt: now,
    updatedAt: now,
    subtasks: [Subtask(id: 's1', taskId: id, title: 'Sub', isCompleted: true)],
  );
}

void main() {
  group('RecurrenceCalculator', () {
    test('daily, weekly and weekdays', () {
      final fri = DateTime(2026, 12, 11); // Friday
      expect(RecurrenceCalculator.nextDate(fri, Recurrence.daily), DateTime(2026, 12, 12));
      expect(RecurrenceCalculator.nextDate(fri, Recurrence.weekly), DateTime(2026, 12, 18));
      expect(RecurrenceCalculator.nextDate(fri, Recurrence.weekdays), DateTime(2026, 12, 14));
    });

    test('monthly clamps to month length', () {
      expect(RecurrenceCalculator.nextDate(DateTime(2026, 1, 31), Recurrence.monthly), DateTime(2026, 2, 28));
      expect(RecurrenceCalculator.nextDate(DateTime(2026, 12, 15), Recurrence.monthly), DateTime(2027, 1, 15));
    });

    test('next instance shifts times, resets state and keeps a stable series id', () {
      final t = _task(
        id: 'abc',
        due: DateTime(2026, 12, 14),
        done: true,
        completedAt: DateTime(2026, 12, 14, 10),
        recurrence: Recurrence.daily,
        start: DateTime(2026, 12, 14, 9),
        reminder: DateTime(2026, 12, 14, 8, 50),
      );
      var n = 0;
      final next = RecurrenceCalculator.nextInstance(t, newId: () => 'new${n++}');
      expect(next.id, 'abc#20261215');
      expect(next.isCompleted, isFalse);
      expect(next.completedAt, isNull);
      expect(next.dueDate, DateTime(2026, 12, 15));
      expect(next.startTime, DateTime(2026, 12, 15, 9));
      expect(next.reminderAt, DateTime(2026, 12, 15, 8, 50));
      expect(next.subtasks.single.isCompleted, isFalse);
      expect(next.subtasks.single.taskId, 'abc#20261215');

      final third = RecurrenceCalculator.nextInstance(next, newId: () => 'x');
      expect(third.id, 'abc#20261216');
    });
  });

  group('TaskQueries', () {
    test('completion counts tasks due or completed that day', () {
      final day = DateTime(2026, 12, 14);
      final tasks = [
        _task(id: 'a', due: day, done: true, completedAt: day),
        _task(id: 'b', due: day),
        _task(id: 'c', done: true, completedAt: DateTime(2026, 12, 14, 18)),
        _task(id: 'd', due: DateTime(2026, 12, 15)),
      ];
      expect(TaskQueries.completionOn(tasks, day), (2, 3));
    });

    test('overdue tasks show on today only', () {
      final today = DateTime(2026, 12, 14);
      final tasks = [_task(id: 'late', due: DateTime(2026, 12, 10))];
      expect(TaskQueries.forDay(tasks, today, today: today).length, 1);
      expect(TaskQueries.forDay(tasks, DateTime(2026, 12, 15), today: today), isEmpty);
    });
  });

  group('HabitCalculator', () {
    final created = DateTime(2026, 12, 1);

    test('good habit streak ignores a pending today and unscheduled days', () {
      // Weekdays only (Mon–Fri = bits 0..4 = 31).
      final habit = Habit(id: 'h', name: 'Read', weekdays: 31, color: 0, createdAt: created);
      final logs = {
        for (final d in [7, 8, 9, 10, 11]) Dates.dayKey(DateTime(2026, 12, d)): 1, // Mon 7 – Fri 11
      };
      // Monday 14 Dec, nothing logged yet today; weekend 12/13 unscheduled.
      final stats = HabitCalculator.stats(habit, logs, DateTime(2026, 12, 14));
      expect(stats.currentStreak, 5);
      expect(stats.bestStreak, 5);
    });

    test('missed scheduled day breaks the streak', () {
      final habit = Habit(id: 'h', name: 'Run', color: 0, createdAt: created);
      final logs = {
        Dates.dayKey(DateTime(2026, 12, 10)): 1,
        Dates.dayKey(DateTime(2026, 12, 12)): 1,
        Dates.dayKey(DateTime(2026, 12, 13)): 1,
      };
      final stats = HabitCalculator.stats(habit, logs, DateTime(2026, 12, 13));
      expect(stats.currentStreak, 2);
    });

    test('bad habit streak counts clean days since the last slip', () {
      final habit = Habit(id: 'h', name: 'Smoking', kind: HabitKind.bad, color: 0, createdAt: created);
      final logs = {Dates.dayKey(DateTime(2026, 12, 10)): 1};
      final stats = HabitCalculator.stats(habit, logs, DateTime(2026, 12, 14));
      expect(stats.currentStreak, 4); // 11, 12, 13, 14
      expect(stats.totalCompletions, 1);
    });

    test('target count must be reached', () {
      final habit = Habit(id: 'h', name: 'Water', targetCount: 8, color: 0, createdAt: created);
      expect(habit.isDoneWith(7), isFalse);
      expect(habit.isDoneWith(8), isTrue);
    });
  });

  group('ProductivityCalculator', () {
    test('weights tasks, focus and habits', () {
      expect(
        ProductivityCalculator.score(
          tasksDone: 2, tasksTotal: 4, focusMinutes: 60, focusGoalMinutes: 120, habitsDone: 1, habitsTotal: 2),
        50,
      );
      expect(
        ProductivityCalculator.score(
          tasksDone: 4, tasksTotal: 4, focusMinutes: 300, focusGoalMinutes: 120, habitsDone: 2, habitsTotal: 2),
        100,
      );
    });

    test('ignores components with nothing scheduled', () {
      expect(
        ProductivityCalculator.score(
          tasksDone: 0, tasksTotal: 0, focusMinutes: 120, focusGoalMinutes: 120, habitsDone: 0, habitsTotal: 0),
        100,
      );
    });
  });

  group('MedicineSchedule', () {
    test('builds doses with taken / pending / missed states', () {
      final day = DateTime(2026, 12, 14);
      final med = Medicine(id: 'm', name: 'Vitamin D', times: const [8 * 60, 20 * 60], startDate: day, color: 0);
      final taken = MedicineLog(
        id: MedicineSchedule.logId('m', DateTime(2026, 12, 14, 8)),
        medicineId: 'm',
        scheduledAt: DateTime(2026, 12, 14, 8),
        status: DoseStatus.taken,
        actedAt: DateTime(2026, 12, 14, 8, 5),
      );
      final doses = MedicineSchedule.dosesOn(day, [med], [taken], now: DateTime(2026, 12, 14, 12));
      expect(doses.map((d) => d.status), [DoseStatus.taken, DoseStatus.pending]);

      final late = MedicineSchedule.dosesOn(day, [med], const [], now: DateTime(2026, 12, 14, 23));
      expect(late.map((d) => d.status), [DoseStatus.missed, DoseStatus.missed]);
    });

    test('respects course dates', () {
      final med = Medicine(
        id: 'm',
        name: 'Antibiotic',
        times: const [480],
        startDate: DateTime(2026, 12, 10),
        endDate: DateTime(2026, 12, 12),
        color: 0,
      );
      expect(med.isActiveOn(DateTime(2026, 12, 11)), isTrue);
      expect(med.isActiveOn(DateTime(2026, 12, 13)), isFalse);
    });
  });

  group('Settings + utilities', () {
    test('settings round-trip through the preferences map', () {
      final s = const AppSettings().copyWith(
        userName: 'Asha',
        waterGoalMl: 3000,
        currencyCode: 'INR',
        hiddenSections: {DashboardSection.finance},
        dashboardOrder: [...DashboardSection.defaultOrder.reversed],
      );
      final back = AppSettings.fromMap(s.toMap());
      expect(back.userName, 'Asha');
      expect(back.waterGoalMl, 3000);
      expect(back.currencyCode, 'INR');
      expect(back.hiddenSections, {DashboardSection.finance});
      expect(back.dashboardOrder.first, DashboardSection.weekly);
    });

    test('money parsing uses minor units', () {
      expect(MoneyFormatter.parseToMinor('1,250.50'), 125050);
      expect(MoneyFormatter.parseToMinor('abc'), isNull);
    });

    test('notification ids are stable and positive', () {
      final a = Ids.notificationId('task:123');
      expect(a, Ids.notificationId('task:123'));
      expect(a, isNonNegative);
      expect(a, isNot(Ids.notificationId('task:124')));
    });

    test('date ranges', () {
      final r = DateRange.lastDays(7, DateTime(2026, 12, 14, 15));
      expect(r.start, DateTime(2026, 12, 8));
      expect(r.end, DateTime(2026, 12, 15));
      expect(r.days.length, 7);
    });
  });
}
