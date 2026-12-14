import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../settings/data/preferences_repository.dart';
import '../../settings/presentation/settings_controller.dart';
import '../data/sync_service.dart';

final syncServiceProvider = Provider<SyncService?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return SyncService(
    ref.watch(databaseProvider),
    FirebaseFirestore.instance,
    ref.watch(preferencesRepositoryProvider),
  );
});

final lastSyncAtProvider = StreamProvider<DateTime?>((ref) {
  return ref.watch(preferencesRepositoryProvider).watch(PrefKeys.lastSyncAt).map((raw) {
    final ms = int.tryParse(raw ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  });
});

enum SyncPhase { idle, syncing, success, error }

class SyncStatus {
  const SyncStatus(this.phase, {this.message});

  final SyncPhase phase;
  final String? message;
}

class SyncController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() => const SyncStatus(SyncPhase.idle);

  Future<void> syncNow() async {
    if (state.phase == SyncPhase.syncing) return;
    final service = ref.read(syncServiceProvider);
    final user = ref.read(authRepositoryProvider).currentUser;
    if (service == null || user == null) return;
    state = const SyncStatus(SyncPhase.syncing);
    try {
      final r = await service.sync(user.uid);
      state = SyncStatus(SyncPhase.success, message: '↓${r.pulled} ↑${r.pushed}');
    } catch (e, st) {
      debugPrint('Sync failed: $e\n$st');
      state = SyncStatus(SyncPhase.error, message: e.toString());
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(SyncController.new);
