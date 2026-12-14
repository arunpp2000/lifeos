import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/auth_repository.dart';
import 'auth_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_signUp) {
        await repo.signUp(email: _email.text, password: _password.text, name: _name.text);
      } else {
        await repo.signIn(email: _email.text, password: _password.text);
      }
      if (mounted) context.pop();
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email first, then tap "Forgot password".');
      return;
    }
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) showAppSnack(context, 'Password reset email sent to $email');
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = ref.watch(authRepositoryProvider).isAvailable;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            children: [
              const IconBadge(icon: Icons.cloud_sync_rounded, color: AppColors.primary, size: 64),
              gap24,
              Text(_signUp ? 'Create your account' : 'Welcome back', style: context.textTheme.headlineMedium),
              gap8,
              Text(
                'Sign in to back up your data and sync across devices. '
                'LifeOS works fully offline without an account.',
                style: context.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
              ),
              gap32,
              if (!available)
                AppCard(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderColor: AppColors.warning.withValues(alpha: 0.3),
                  child: Text(
                    'Firebase is not configured for this build. Run `flutterfire configure` in the project, '
                    'then rebuild to enable accounts and sync.',
                    style: context.textTheme.bodyMedium,
                  ),
                )
              else ...[
                if (_signUp) ...[
                  CustomTextField(
                    controller: _name,
                    label: 'Name',
                    hint: 'Your name',
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                  ),
                  gap16,
                ],
                CustomTextField(
                  controller: _email,
                  label: 'Email',
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textCapitalization: TextCapitalization.none,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                gap16,
                CustomTextField(
                  controller: _password,
                  label: 'Password',
                  hint: 'At least 6 characters',
                  obscureText: _obscure,
                  textCapitalization: TextCapitalization.none,
                  autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                  onSubmitted: (_) => _submit(),
                  suffix: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                  validator: (v) => (v == null || v.length < 6) ? 'Use at least 6 characters' : null,
                ),
                if (!_signUp)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(onPressed: _reset, child: const Text('Forgot password?')),
                  ),
                if (_error != null) ...[
                  gap8,
                  Text(_error!, style: context.textTheme.bodyMedium?.copyWith(color: AppColors.error)),
                ],
                gap24,
                PrimaryButton(
                  label: _signUp ? 'Create account' : 'Sign in',
                  isLoading: _busy,
                  onPressed: _submit,
                ),
                gap12,
                Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _signUp = !_signUp;
                      _error = null;
                    }),
                    child: Text(_signUp ? 'I already have an account' : 'New here? Create an account'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
