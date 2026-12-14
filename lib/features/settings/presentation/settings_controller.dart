import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/preferences_repository.dart';
import '../domain/app_settings.dart';

final preferencesRepositoryProvider = Provider<PreferencesRepository>(
  (ref) => PreferencesRepository(ref.watch(databaseProvider)),
);

/// Settings loaded before `runApp` (overridden in bootstrap).
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(initialSettingsProvider);

  /// Applies [change], updates listeners immediately and persists.
  Future<void> save(AppSettings Function(AppSettings current) change) async {
    final next = change(state);
    state = next;
    await ref.read(preferencesRepositoryProvider).writeAll(next.toMap());
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
