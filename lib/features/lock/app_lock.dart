import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/core_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../settings/presentation/settings_controller.dart';

/// `true` while the app is locked behind the PIN screen.
class AppLockController extends Notifier<bool> {
  DateTime? _backgroundedAt;

  static const relockAfter = Duration(seconds: 30);

  @override
  bool build() => ref.read(settingsProvider).appLockEnabled;

  void onBackgrounded() => _backgroundedAt = DateTime.now();

  void onResumed() {
    if (!ref.read(settingsProvider).appLockEnabled) return;
    final at = _backgroundedAt;
    if (at != null && DateTime.now().difference(at) >= relockAfter) state = true;
  }

  Future<bool> unlock(String pin) async {
    final ok = await ref.read(secureStorageProvider).verifyPin(pin);
    if (ok) state = false;
    return ok;
  }

  void unlockWithoutPin() => state = false;
}

final appLockProvider = NotifierProvider<AppLockController, bool>(AppLockController.new);

/// Overlays the PIN screen over the whole app when locked.
class AppLockGate extends ConsumerWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(appLockProvider);
    return Stack(
      children: [
        child,
        if (locked)
          Positioned.fill(
            child: PinEntryView(
              title: 'Enter your PIN',
              subtitle: 'LifeOS is locked',
              onCompleted: (pin) => ref.read(appLockProvider.notifier).unlock(pin),
            ),
          ),
      ],
    );
  }
}

/// Runs the two-step "choose PIN / confirm PIN" flow. Returns true if a PIN was saved.
Future<bool> showPinSetup(BuildContext context, WidgetRef ref) async {
  String? first;
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (routeContext) => StatefulBuilder(
        builder: (context, setState) => PinEntryView(
          title: first == null ? 'Choose a 4-digit PIN' : 'Confirm your PIN',
          subtitle: first == null ? 'You will need it to open LifeOS' : 'Enter the same PIN again',
          showClose: true,
          onCompleted: (pin) async {
            if (first == null) {
              setState(() => first = pin);
              return true;
            }
            if (pin != first) {
              setState(() => first = null);
              return false;
            }
            await ref.read(secureStorageProvider).setPin(pin);
            if (routeContext.mounted) Navigator.of(routeContext).pop(true);
            return true;
          },
        ),
      ),
    ),
  );
  return saved ?? false;
}

class PinEntryView extends StatefulWidget {
  const PinEntryView({
    super.key,
    required this.title,
    required this.onCompleted,
    this.subtitle,
    this.length = 4,
    this.showClose = false,
  });

  final String title;
  final String? subtitle;
  final int length;
  final bool showClose;

  /// Returns true if the PIN was accepted; false triggers a shake + reset.
  final Future<bool> Function(String pin) onCompleted;

  @override
  State<PinEntryView> createState() => _PinEntryViewState();
}

class _PinEntryViewState extends State<PinEntryView> with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _error = false;
  bool _checking = false;
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));

  @override
  void didUpdateWidget(PinEntryView old) {
    super.didUpdateWidget(old);
    if (old.title != widget.title) _pin = '';
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  Future<void> _tap(String digit) async {
    if (_checking || _pin.length >= widget.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += digit;
      _error = false;
    });
    if (_pin.length == widget.length) {
      _checking = true;
      final ok = await widget.onCompleted(_pin);
      _checking = false;
      if (!mounted) return;
      if (!ok) {
        HapticFeedback.heavyImpact();
        _shake.forward(from: 0);
        setState(() {
          _error = true;
          _pin = '';
        });
      } else {
        setState(() => _pin = '');
      }
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.background,
      child: SafeArea(
        child: Column(
          children: [
            if (widget.showClose)
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
            const Spacer(),
            const Icon(Icons.lock_rounded, color: AppColors.primary, size: 40),
            gap20,
            Text(widget.title, style: context.textTheme.headlineSmall),
            if (widget.subtitle != null) ...[
              gap8,
              Text(
                _error ? 'That didn’t match. Try again.' : widget.subtitle!,
                style: context.textTheme.bodyMedium?.copyWith(color: _error ? AppColors.error : p.textSecondary),
              ),
            ],
            gap32,
            AnimatedBuilder(
              animation: _shake,
              builder: (context, child) {
                final t = _shake.value;
                final dx = t == 0 ? 0.0 : 12 * (1 - t) * (((t * 10).floor().isEven) ? 1 : -1);
                return Transform.translate(offset: Offset(dx, 0), child: child);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < widget.length; i++)
                    AnimatedContainer(
                      duration: Motion.fast,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _pin.length ? (_error ? AppColors.error : AppColors.primary) : Colors.transparent,
                        border: Border.all(color: _error ? AppColors.error : p.textTertiary, width: 2),
                      ),
                    ),
                ],
              ),
            ),
            const Spacer(),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['', '0', '<'],
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final key in row)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _Key(
                          label: key,
                          onTap: key.isEmpty
                              ? null
                              : key == '<'
                                  ? _backspace
                                  : () => _tap(key),
                        ),
                      ),
                  ],
                ),
              ),
            gap32,
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox(width: 72, height: 72);
    final p = context.palette;
    return Material(
      color: label == '<' ? Colors.transparent : p.surface,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 72,
          child: Center(
            child: label == '<'
                ? Icon(Icons.backspace_outlined, color: p.textSecondary)
                : Text(label, style: context.textTheme.headlineSmall),
          ),
        ),
      ),
    );
  }
}
