import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/reminder_scheduler.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/ids.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/focus_session.dart';
import 'focus_providers.dart';

enum FocusPhase { idle, focusing, paused, onBreak }

class FocusTimerState {
  const FocusTimerState({
    required this.phase,
    required this.mode,
    required this.total,
    required this.remaining,
    this.endsAt,
    this.sessionStartedAt,
    this.taskId,
    this.label = 'Focus',
    this.completedRounds = 0,
    this.interruptions = 0,
    this.isLongBreak = false,
    this.customMinutes = 30,
  });

  final FocusPhase phase;
  final FocusMode mode;
  final Duration total;
  final Duration remaining;
  final DateTime? endsAt;
  final DateTime? sessionStartedAt;
  final String? taskId;
  final String label;
  final int completedRounds;
  final int interruptions;
  final bool isLongBreak;
  final int customMinutes;

  bool get isActive => phase != FocusPhase.idle;
  bool get isFocusing => phase == FocusPhase.focusing || phase == FocusPhase.paused;

  double get progress {
    if (total.inSeconds == 0) return 0;
    return (1 - remaining.inSeconds / total.inSeconds).clamp(0.0, 1.0).toDouble();
  }

  FocusTimerState copyWith({
    FocusPhase? phase,
    FocusMode? mode,
    Duration? total,
    Duration? remaining,
    DateTime? endsAt,
    bool clearEndsAt = false,
    DateTime? sessionStartedAt,
    String? taskId,
    bool clearTask = false,
    String? label,
    int? completedRounds,
    int? interruptions,
    bool? isLongBreak,
    int? customMinutes,
  }) {
    return FocusTimerState(
      phase: phase ?? this.phase,
      mode: mode ?? this.mode,
      total: total ?? this.total,
      remaining: remaining ?? this.remaining,
      endsAt: clearEndsAt ? null : (endsAt ?? this.endsAt),
      sessionStartedAt: sessionStartedAt ?? this.sessionStartedAt,
      taskId: clearTask ? null : (taskId ?? this.taskId),
      label: label ?? this.label,
      completedRounds: completedRounds ?? this.completedRounds,
      interruptions: interruptions ?? this.interruptions,
      isLongBreak: isLongBreak ?? this.isLongBreak,
      customMinutes: customMinutes ?? this.customMinutes,
    );
  }
}

/// Drives the focus timer. Time is derived from [FocusTimerState.endsAt] so the
/// countdown stays correct even if the app is backgrounded.
class FocusTimerController extends Notifier<FocusTimerState> {
  Timer? _ticker;
  bool _dndEnabledByUs = false;
  bool _completing = false;

  static final _focusEndId = Ids.notificationId('focus-timer:focus');
  static final _breakEndId = Ids.notificationId('focus-timer:break');

  Future<void> _cancelAlerts() async {
    final scheduler = ref.read(reminderSchedulerProvider);
    await scheduler.cancel(_focusEndId);
    await scheduler.cancel(_breakEndId);
  }

  @override
  FocusTimerState build() {
    ref.onDispose(() => _ticker?.cancel());
    final minutes = ref.read(settingsProvider).pomodoroMinutes;
    return FocusTimerState(
      phase: FocusPhase.idle,
      mode: FocusMode.pomodoro,
      total: Duration(minutes: minutes),
      remaining: Duration(minutes: minutes),
    );
  }

  int _focusMinutes(FocusMode mode, int custom) {
    final s = ref.read(settingsProvider);
    return switch (mode) {
      FocusMode.pomodoro => s.pomodoroMinutes,
      FocusMode.deepWork => s.deepWorkMinutes,
      FocusMode.custom => custom,
    };
  }

  void selectMode(FocusMode mode) {
    if (state.isActive) return;
    final d = Duration(minutes: _focusMinutes(mode, state.customMinutes));
    state = state.copyWith(mode: mode, total: d, remaining: d);
  }

  void setCustomMinutes(int minutes) {
    if (state.isActive) return;
    final d = Duration(minutes: minutes);
    state = state.copyWith(customMinutes: minutes, total: d, remaining: d);
  }

  void setTask(String? taskId, String label) {
    state = taskId == null
        ? state.copyWith(clearTask: true, label: label)
        : state.copyWith(taskId: taskId, label: label);
  }

  /// Re-reads durations after settings change (only while idle).
  void syncWithSettings() => selectMode(state.mode);

  Future<void> start() async {
    if (state.isActive) return;
    final now = DateTime.now();
    final total = Duration(minutes: _focusMinutes(state.mode, state.customMinutes));
    state = state.copyWith(
      phase: FocusPhase.focusing,
      total: total,
      remaining: total,
      endsAt: now.add(total),
      sessionStartedAt: now,
      interruptions: 0,
    );
    _startTicker();
    await _scheduleAlert('Focus session complete', 'Nice work on "${state.label}". Time for a break.');
    await _setDnd(true);
  }

  Future<void> pause() async {
    final endsAt = state.endsAt;
    if (state.phase != FocusPhase.focusing || endsAt == null) return;
    _ticker?.cancel();
    state = state.copyWith(
      phase: FocusPhase.paused,
      remaining: endsAt.difference(DateTime.now()),
      clearEndsAt: true,
      interruptions: state.interruptions + 1,
    );
    await _cancelAlerts();
  }

  Future<void> resume() async {
    if (state.phase != FocusPhase.paused) return;
    state = state.copyWith(
      phase: FocusPhase.focusing,
      endsAt: DateTime.now().add(state.remaining),
    );
    _startTicker();
    await _scheduleAlert('Focus session complete', 'Nice work on "${state.label}". Time for a break.');
  }

  /// Stops early. Sessions of at least one minute are kept as partial.
  Future<void> stop() async {
    _ticker?.cancel();
    if (state.isFocusing) {
      final remaining = state.endsAt?.difference(DateTime.now()) ?? state.remaining;
      final elapsed = state.total - remaining;
      if (elapsed.inSeconds >= 60) {
        await _saveSession(completed: false, seconds: elapsed.inSeconds);
      }
    }
    await _cancelAlerts();
    await _setDnd(false);
    _resetToIdle();
  }

  Future<void> skipBreak() async {
    _ticker?.cancel();
    await _cancelAlerts();
    _resetToIdle();
  }

  void _resetToIdle() {
    final d = Duration(minutes: _focusMinutes(state.mode, state.customMinutes));
    state = state.copyWith(
      phase: FocusPhase.idle,
      total: d,
      remaining: d,
      clearEndsAt: true,
      isLongBreak: false,
    );
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  /// Called every second and when the app resumes.
  void tick() => _tick();

  void _tick() {
    final endsAt = state.endsAt;
    if (endsAt == null) return;
    final remaining = endsAt.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _onPhaseComplete(endsAt);
    } else {
      state = state.copyWith(remaining: remaining);
    }
  }

  Future<void> _onPhaseComplete(DateTime phaseEnd) async {
    if (_completing) return;
    _completing = true;
    try {
      await _completePhase(phaseEnd);
    } finally {
      _completing = false;
    }
  }

  Future<void> _completePhase(DateTime phaseEnd) async {
    _ticker?.cancel();
    if (state.phase == FocusPhase.focusing) {
      await _saveSession(completed: true, seconds: state.total.inSeconds);
      await _setDnd(false);
      final rounds = state.completedRounds + 1;
      final s = ref.read(settingsProvider);
      final isLong = state.mode == FocusMode.pomodoro && rounds % 4 == 0;
      final breakMinutes = switch (state.mode) {
        FocusMode.deepWork => s.shortBreakMinutes * 2,
        _ => isLong ? s.longBreakMinutes : s.shortBreakMinutes,
      };
      final breakDuration = Duration(minutes: breakMinutes);
      final breakEnds = phaseEnd.add(breakDuration);
      state = state.copyWith(
        phase: FocusPhase.onBreak,
        total: breakDuration,
        remaining: breakEnds.difference(DateTime.now()),
        endsAt: breakEnds,
        completedRounds: rounds,
        isLongBreak: isLong,
      );
      _startTicker();
      await _scheduleAlert('Break is over', 'Ready for round ${rounds + 1}?', isBreak: true);
      _tick();
    } else if (state.phase == FocusPhase.onBreak) {
      _resetToIdle();
    }
  }

  Future<void> _saveSession({required bool completed, required int seconds}) async {
    final started = state.sessionStartedAt ?? DateTime.now().subtract(Duration(seconds: seconds));
    await ref.read(focusRepositoryProvider).save(
          FocusSession(
            id: Ids.newId(),
            taskId: state.taskId,
            label: state.label,
            mode: state.mode,
            plannedMinutes: state.total.inMinutes,
            actualSeconds: seconds,
            startedAt: started,
            endedAt: DateTime.now(),
            completed: completed,
            interruptions: state.interruptions,
          ),
        );
  }

  Future<void> _scheduleAlert(String title, String body, {bool isBreak = false}) async {
    final endsAt = state.endsAt;
    if (endsAt == null) return;
    final id = isBreak ? _breakEndId : _focusEndId;
    final scheduler = ref.read(reminderSchedulerProvider);
    await scheduler.cancel(id);
    await scheduler.scheduleOnce(
      id: id,
      title: title,
      body: body,
      when: endsAt,
      channel: ReminderChannel.focus,
      payload: '/focus',
    );
  }

  Future<void> _setDnd(bool enable) async {
    final bridge = ref.read(nativeBridgeProvider);
    if (enable) {
      if (!ref.read(settingsProvider).dndDuringFocus) return;
      if (!await bridge.hasDndAccess()) return;
      _dndEnabledByUs = await bridge.setDoNotDisturb(true);
    } else if (_dndEnabledByUs) {
      await bridge.setDoNotDisturb(false);
      _dndEnabledByUs = false;
    }
  }
}

final focusTimerProvider =
    NotifierProvider<FocusTimerController, FocusTimerState>(FocusTimerController.new);
