import '../utils/date_utils.dart';

/// Route paths and typed location builders.
abstract final class Routes {
  // Bottom navigation branches
  static const home = '/home';
  static const tasks = '/tasks';
  static const focus = '/focus';
  static const insights = '/insights';
  static const profile = '/profile';

  // Full-screen routes
  static const onboarding = '/onboarding';
  static const taskEditor = '/task-editor';
  static const habits = '/habits';
  static const habitEditor = '/habit-editor';
  static const habitDetail = '/habit';
  static const health = '/health';
  static const medicine = '/medicine';
  static const medicineEditor = '/medicine-editor';
  static const finance = '/finance';
  static const assistant = '/assistant';
  static const diet = '/diet';
  static const learning = '/learning';
  static const dashboardSettings = '/dashboard-settings';
  static const auth = '/auth';
  static const appBlocker = '/app-blocker';

  static String _withQuery(String path, Map<String, String> query) =>
      query.isEmpty ? path : Uri(path: path, queryParameters: query).toString();

  static String taskEditorFor({String? id, DateTime? date}) => _withQuery(taskEditor, {
        if (id != null) 'id': id,
        if (date != null) 'date': Dates.dayKey(date),
      });

  static String habitEditorFor({String? id}) => _withQuery(habitEditor, {if (id != null) 'id': id});

  static String habitDetailFor(String id) => _withQuery(habitDetail, {'id': id});

  static String medicineEditorFor({String? id}) =>
      _withQuery(medicineEditor, {if (id != null) 'id': id});

  /// Parses a [Dates.dayKey] string back into a date.
  static DateTime? parseDayKey(String? key) {
    if (key == null || key.length != 8) return null;
    final y = int.tryParse(key.substring(0, 4));
    final m = int.tryParse(key.substring(4, 6));
    final d = int.tryParse(key.substring(6, 8));
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}
