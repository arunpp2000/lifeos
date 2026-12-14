import 'package:drift/drift.dart';

/// Columns shared by every synced table. Rows are never hard-deleted so
/// deletions can propagate to the cloud; queries filter on [isDeleted].
mixin SyncColumns on Table {
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
}

// ───────────────────────────── Tasks ─────────────────────────────

@DataClassName('TaskCategoryRow')
class TaskCategories extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get color => integer()();
  TextColumn get icon => text().withDefault(const Constant('folder'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TaskRow')
class Tasks extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  TextColumn get notes => text().nullable()();
  TextColumn get categoryId => text().nullable()();

  /// 0 low, 1 medium, 2 high, 3 urgent.
  IntColumn get priority => integer().withDefault(const Constant(1))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  DateTimeColumn get startTime => dateTime().nullable()();
  DateTimeColumn get endTime => dateTime().nullable()();

  /// none | daily | weekdays | weekly | monthly
  TextColumn get recurrence => text().withDefault(const Constant('none'))();
  DateTimeColumn get reminderAt => dateTime().nullable()();
  IntColumn get estimatedMinutes => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SubtaskRow')
class Subtasks extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get taskId => text()();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

// ───────────────────────────── Focus ─────────────────────────────

@DataClassName('FocusSessionRow')
class FocusSessions extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get taskId => text().nullable()();
  TextColumn get label => text().withDefault(const Constant('Focus'))();

  /// pomodoro | deepWork | custom
  TextColumn get mode => text().withDefault(const Constant('pomodoro'))();
  IntColumn get plannedMinutes => integer()();
  IntColumn get actualSeconds => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  IntColumn get interruptions => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

// ───────────────────────────── Habits ────────────────────────────

@DataClassName('HabitRow')
class Habits extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get description => text().nullable()();

  /// good | bad
  TextColumn get kind => text().withDefault(const Constant('good'))();

  /// Bitmask of scheduled weekdays, bit 0 = Monday … bit 6 = Sunday.
  IntColumn get weekdays => integer().withDefault(const Constant(127))();
  IntColumn get targetCount => integer().withDefault(const Constant(1))();
  TextColumn get unit => text().nullable()();
  IntColumn get color => integer()();
  TextColumn get icon => text().withDefault(const Constant('star'))();

  /// Minutes after midnight for the daily reminder.
  IntColumn get reminderMinutes => integer().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// One row per habit per day. Id is deterministic: `<habitId>_<yyyymmdd>`.
@DataClassName('HabitLogRow')
class HabitLogs extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get habitId => text()();
  DateTimeColumn get day => dateTime()();
  IntColumn get completions => integer().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ───────────────────────────── Health ────────────────────────────

@DataClassName('WaterLogRow')
class WaterLogs extends Table with SyncColumns {
  TextColumn get id => text()();
  IntColumn get amountMl => integer()();
  DateTimeColumn get loggedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('WorkoutRow')
class Workouts extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get type => text()();
  IntColumn get durationMinutes => integer()();
  IntColumn get calories => integer().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get performedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ───────────────────────────── Medicine ──────────────────────────

@DataClassName('MedicineRow')
class Medicines extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get dosage => text().withDefault(const Constant(''))();
  TextColumn get instructions => text().nullable()();

  /// Comma separated minutes-after-midnight, e.g. "480,1260".
  TextColumn get times => text().withDefault(const Constant(''))();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get stock => integer().nullable()();
  IntColumn get color => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Id is deterministic: `<medicineId>_<yyyymmdd>_<minuteOfDay>`.
@DataClassName('MedicineLogRow')
class MedicineLogs extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get medicineId => text()();
  DateTimeColumn get scheduledAt => dateTime()();

  /// taken | skipped
  TextColumn get status => text()();
  DateTimeColumn get actedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ───────────────────────────── Finance ───────────────────────────

@DataClassName('MoneyTransactionRow')
class MoneyTransactions extends Table with SyncColumns {
  TextColumn get id => text()();

  /// expense | income
  TextColumn get kind => text()();

  /// Amount in minor units (paise / cents) to avoid floating point errors.
  IntColumn get amountMinor => integer()();
  TextColumn get category => text()();
  TextColumn get note => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ───────────────────────────── Local only ────────────────────────

/// Key/value app preferences (not synced).
@DataClassName('PreferenceRow')
class Preferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// AI assistant conversation history (not synced).
@DataClassName('ChatMessageRow')
class ChatMessages extends Table {
  TextColumn get id => text()();

  /// user | assistant
  TextColumn get role => text()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime()();
  BoolColumn get isError => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}
