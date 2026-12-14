import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../theme/app_colors.dart';
import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    TaskCategories,
    Tasks,
    Subtasks,
    FocusSessions,
    Habits,
    HabitLogs,
    WaterLogs,
    Workouts,
    Medicines,
    MedicineLogs,
    MoneyTransactions,
    Preferences,
    ChatMessages,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// In-memory database for tests.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createIndexes();
          await _seedDefaults();
        },
        onUpgrade: (m, from, to) async {
          // Add stepwise migrations here as the schema evolves, e.g.
          // if (from < 2) await m.addColumn(tasks, tasks.someNewColumn);
          await _createIndexes();
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static QueryExecutor _openConnection() => driftDatabase(name: 'lifeos');

  Future<void> _createIndexes() async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_tasks_due ON tasks (due_date)',
      'CREATE INDEX IF NOT EXISTS idx_tasks_updated ON tasks (updated_at)',
      'CREATE INDEX IF NOT EXISTS idx_subtasks_task ON subtasks (task_id)',
      'CREATE INDEX IF NOT EXISTS idx_focus_started ON focus_sessions (started_at)',
      'CREATE INDEX IF NOT EXISTS idx_habit_logs_habit_day ON habit_logs (habit_id, day)',
      'CREATE INDEX IF NOT EXISTS idx_water_logged ON water_logs (logged_at)',
      'CREATE INDEX IF NOT EXISTS idx_workouts_performed ON workouts (performed_at)',
      'CREATE INDEX IF NOT EXISTS idx_med_logs_sched ON medicine_logs (scheduled_at)',
      'CREATE INDEX IF NOT EXISTS idx_money_occurred ON money_transactions (occurred_at)',
    ];
    for (final s in statements) {
      await customStatement(s);
    }
  }

  Future<void> _seedDefaults() async {
    final now = DateTime.now();
    final defaults = <(String, String, int, String)>[
      ('cat_personal', 'Personal', AppColors.picker[0].toARGB32(), 'person'),
      ('cat_work', 'Work', AppColors.picker[3].toARGB32(), 'work'),
      ('cat_health', 'Health', AppColors.picker[4].toARGB32(), 'health'),
      ('cat_learning', 'Learning', AppColors.picker[1].toARGB32(), 'school'),
      ('cat_finance', 'Finance', AppColors.picker[5].toARGB32(), 'money'),
    ];
    await batch((b) {
      for (var i = 0; i < defaults.length; i++) {
        final d = defaults[i];
        b.insert(
          taskCategories,
          TaskCategoriesCompanion(
            id: Value(d.$1),
            name: Value(d.$2),
            color: Value(d.$3),
            icon: Value(d.$4),
            sortOrder: Value(i),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  /// Removes every row from every table (used by "erase local data").
  Future<void> wipe() async {
    await transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
    });
  }
}
