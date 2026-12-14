import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/services/native_bridge.dart';
import '../../settings/presentation/settings_controller.dart';
import '../data/app_blocker_repository.dart';
import '../domain/app_block_rule.dart';

final appBlockerRepositoryProvider = Provider<AppBlockerRepository>(
  (ref) => AppBlockerRepository(
    ref.watch(preferencesRepositoryProvider),
    ref.watch(nativeBridgeProvider),
  ),
);

/// Initial rules loaded in `bootstrap.dart` so UI renders synchronously.
final initialAppBlockRulesProvider = Provider<List<AppBlockRule>>((ref) => const []);

class AppBlockRulesController extends Notifier<List<AppBlockRule>> {
  @override
  List<AppBlockRule> build() => ref.watch(initialAppBlockRulesProvider);

  Future<void> upsert(AppBlockRule rule) async {
    final existingIndex = state.indexWhere((r) => r.id == rule.id || r.packageName == rule.packageName);
    final next = [...state];
    if (existingIndex >= 0) {
      next[existingIndex] = rule;
    } else {
      next.add(rule);
    }
    state = next;
    await ref.read(appBlockerRepositoryProvider).saveRules(next);
  }

  Future<void> toggleEnabled(String id, bool enabled) async {
    final next = [
      for (final r in state)
        if (r.id == id) r.copyWith(enabled: enabled) else r,
    ];
    state = next;
    await ref.read(appBlockerRepositoryProvider).saveRules(next);
  }

  Future<void> delete(String id) async {
    final next = state.where((r) => r.id != id).toList();
    state = next;
    await ref.read(appBlockerRepositoryProvider).saveRules(next);
  }

  Future<void> reload() async {
    state = await ref.read(appBlockerRepositoryProvider).loadRules();
  }
}

final appBlockRulesProvider =
    NotifierProvider<AppBlockRulesController, List<AppBlockRule>>(AppBlockRulesController.new);

final installedAppsProvider = FutureProvider<List<InstalledAppInfo>>((ref) {
  return ref.watch(appBlockerRepositoryProvider).getInstalledApps();
});

final appBlockerServiceEnabledProvider = FutureProvider<bool>((ref) {
  return ref.watch(appBlockerRepositoryProvider).isServiceEnabled();
});
