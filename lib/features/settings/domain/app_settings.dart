import '../../home/domain/dashboard_section.dart';

enum AppThemeMode { system, dark, light }

/// User preferences. Persisted as key/value strings in the `preferences` table.
class AppSettings {
  const AppSettings({
    this.userName = '',
    this.themeMode = AppThemeMode.dark,
    this.onboardingDone = false,
    this.waterGoalMl = 2500,
    this.focusGoalMinutes = 120,
    this.workoutGoalMinutes = 30,
    this.dailyTaskGoal = 5,
    this.monthlyBudgetMinor = 0,
    this.currencyCode = 'USD',
    this.pomodoroMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.deepWorkMinutes = 50,
    this.dndDuringFocus = false,
    this.notificationsEnabled = true,
    this.dailyReviewEnabled = true,
    this.appLockEnabled = false,
    this.assistantEndpoint = '',
    this.dashboardOrder = DashboardSection.defaultOrder,
    this.hiddenSections = const <DashboardSection>{},
  });

  final String userName;
  final AppThemeMode themeMode;
  final bool onboardingDone;
  final int waterGoalMl;
  final int focusGoalMinutes;
  final int workoutGoalMinutes;
  final int dailyTaskGoal;
  final int monthlyBudgetMinor;
  final String currencyCode;
  final int pomodoroMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int deepWorkMinutes;
  final bool dndDuringFocus;
  final bool notificationsEnabled;
  final bool dailyReviewEnabled;
  final bool appLockEnabled;

  /// Full URL of the AI assistant HTTPS function (see `functions/`).
  final String assistantEndpoint;
  final List<DashboardSection> dashboardOrder;
  final Set<DashboardSection> hiddenSections;

  String get firstName {
    final trimmed = userName.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  List<DashboardSection> get visibleSections =>
      dashboardOrder.where((s) => !hiddenSections.contains(s)).toList();

  AppSettings copyWith({
    String? userName,
    AppThemeMode? themeMode,
    bool? onboardingDone,
    int? waterGoalMl,
    int? focusGoalMinutes,
    int? workoutGoalMinutes,
    int? dailyTaskGoal,
    int? monthlyBudgetMinor,
    String? currencyCode,
    int? pomodoroMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? deepWorkMinutes,
    bool? dndDuringFocus,
    bool? notificationsEnabled,
    bool? dailyReviewEnabled,
    bool? appLockEnabled,
    String? assistantEndpoint,
    List<DashboardSection>? dashboardOrder,
    Set<DashboardSection>? hiddenSections,
  }) {
    return AppSettings(
      userName: userName ?? this.userName,
      themeMode: themeMode ?? this.themeMode,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      waterGoalMl: waterGoalMl ?? this.waterGoalMl,
      focusGoalMinutes: focusGoalMinutes ?? this.focusGoalMinutes,
      workoutGoalMinutes: workoutGoalMinutes ?? this.workoutGoalMinutes,
      dailyTaskGoal: dailyTaskGoal ?? this.dailyTaskGoal,
      monthlyBudgetMinor: monthlyBudgetMinor ?? this.monthlyBudgetMinor,
      currencyCode: currencyCode ?? this.currencyCode,
      pomodoroMinutes: pomodoroMinutes ?? this.pomodoroMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      deepWorkMinutes: deepWorkMinutes ?? this.deepWorkMinutes,
      dndDuringFocus: dndDuringFocus ?? this.dndDuringFocus,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      dailyReviewEnabled: dailyReviewEnabled ?? this.dailyReviewEnabled,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      assistantEndpoint: assistantEndpoint ?? this.assistantEndpoint,
      dashboardOrder: dashboardOrder ?? this.dashboardOrder,
      hiddenSections: hiddenSections ?? this.hiddenSections,
    );
  }

  Map<String, String> toMap() => {
        'userName': userName,
        'themeMode': themeMode.name,
        'onboardingDone': '$onboardingDone',
        'waterGoalMl': '$waterGoalMl',
        'focusGoalMinutes': '$focusGoalMinutes',
        'workoutGoalMinutes': '$workoutGoalMinutes',
        'dailyTaskGoal': '$dailyTaskGoal',
        'monthlyBudgetMinor': '$monthlyBudgetMinor',
        'currencyCode': currencyCode,
        'pomodoroMinutes': '$pomodoroMinutes',
        'shortBreakMinutes': '$shortBreakMinutes',
        'longBreakMinutes': '$longBreakMinutes',
        'deepWorkMinutes': '$deepWorkMinutes',
        'dndDuringFocus': '$dndDuringFocus',
        'notificationsEnabled': '$notificationsEnabled',
        'dailyReviewEnabled': '$dailyReviewEnabled',
        'appLockEnabled': '$appLockEnabled',
        'assistantEndpoint': assistantEndpoint,
        'dashboardOrder': dashboardOrder.map((s) => s.name).join(','),
        'hiddenSections': hiddenSections.map((s) => s.name).join(','),
      };

  factory AppSettings.fromMap(Map<String, String> m, {String defaultCurrency = 'USD'}) {
    const d = AppSettings();
    int i(String k, int fallback) => int.tryParse(m[k] ?? '') ?? fallback;
    bool b(String k, bool fallback) => m[k] == null ? fallback : m[k] == 'true';
    List<DashboardSection> sections(String? raw) => (raw ?? '')
        .split(',')
        .map(DashboardSection.tryParse)
        .whereType<DashboardSection>()
        .toList();

    var order = sections(m['dashboardOrder']);
    if (order.isEmpty) order = DashboardSection.defaultOrder;
    // Append sections added in newer versions.
    for (final s in DashboardSection.defaultOrder) {
      if (!order.contains(s)) order = [...order, s];
    }

    return AppSettings(
      userName: m['userName'] ?? d.userName,
      themeMode: AppThemeMode.values.firstWhere(
        (t) => t.name == m['themeMode'],
        orElse: () => d.themeMode,
      ),
      onboardingDone: b('onboardingDone', d.onboardingDone),
      waterGoalMl: i('waterGoalMl', d.waterGoalMl),
      focusGoalMinutes: i('focusGoalMinutes', d.focusGoalMinutes),
      workoutGoalMinutes: i('workoutGoalMinutes', d.workoutGoalMinutes),
      dailyTaskGoal: i('dailyTaskGoal', d.dailyTaskGoal),
      monthlyBudgetMinor: i('monthlyBudgetMinor', d.monthlyBudgetMinor),
      currencyCode: (m['currencyCode']?.isNotEmpty ?? false) ? m['currencyCode']! : defaultCurrency,
      pomodoroMinutes: i('pomodoroMinutes', d.pomodoroMinutes),
      shortBreakMinutes: i('shortBreakMinutes', d.shortBreakMinutes),
      longBreakMinutes: i('longBreakMinutes', d.longBreakMinutes),
      deepWorkMinutes: i('deepWorkMinutes', d.deepWorkMinutes),
      dndDuringFocus: b('dndDuringFocus', d.dndDuringFocus),
      notificationsEnabled: b('notificationsEnabled', d.notificationsEnabled),
      dailyReviewEnabled: b('dailyReviewEnabled', d.dailyReviewEnabled),
      appLockEnabled: b('appLockEnabled', d.appLockEnabled),
      assistantEndpoint: m['assistantEndpoint'] ?? d.assistantEndpoint,
      dashboardOrder: order,
      hiddenSections: sections(m['hiddenSections']).toSet(),
    );
  }
}
