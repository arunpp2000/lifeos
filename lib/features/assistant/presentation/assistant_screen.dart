import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/assistant.dart';
import 'assistant_providers.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  static const _suggestions = [
    'Plan my day based on my tasks',
    'How did my week go?',
    'Suggest a habit that fits my goals',
    'Help me stay focused this afternoon',
    'Where can I cut spending this month?',
  ];

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    setState(() => _sending = true);
    final contextData = ref.read(assistantContextProvider);
    await ref.read(assistantRepositoryProvider).send(text, contextData);
    if (mounted) setState(() => _sending = false);
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: Motion.medium,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatMessagesProvider);
    final signedIn = ref.watch(authStateProvider).dataOrNull != null;
    final endpoint = ref.watch(settingsProvider.select((s) => s.assistantEndpoint));
    final configured = endpoint.trim().isNotEmpty;

    ref.listen(chatMessagesProvider, (_, __) => _scrollToEnd());

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: AppColors.assistant, size: 22),
            gap8,
            Text('Assistant'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear conversation',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              final ok = await ConfirmationDialog.show(
                context,
                title: 'Clear conversation?',
                message: 'Your chat history on this device will be deleted.',
                confirmLabel: 'Clear',
                destructive: true,
              );
              if (ok) await ref.read(assistantRepositoryProvider).clear();
            },
          ),
          gap8,
        ],
      ),
      body: Column(
        children: [
          if (!configured || !signedIn)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: AppCard(
                color: AppColors.assistant.withValues(alpha: 0.08),
                borderColor: AppColors.assistant.withValues(alpha: 0.3),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.assistant),
                    gap12,
                    Expanded(
                      child: Text(
                        !configured
                            ? 'Connect the assistant backend in Profile → AI assistant to start chatting.'
                            : 'Sign in so the assistant can verify your requests.',
                        style: context.textTheme.bodySmall?.copyWith(color: context.palette.textPrimary),
                      ),
                    ),
                    TextButton(
                      onPressed: () => configured ? context.push(Routes.auth) : context.go(Routes.profile),
                      child: Text(configured ? 'Sign in' : 'Set up'),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: AsyncValueView<List<ChatMessage>>(
              value: messages,
              data: (list) {
                if (list.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    children: [
                      const EmptyStateWidget(
                        icon: Icons.auto_awesome_rounded,
                        title: 'Your personal assistant',
                        message: 'Ask about your day, plans, habits or spending. '
                            'Answers use a summary of today’s LifeOS data.',
                        accent: AppColors.assistant,
                        compact: true,
                      ),
                      gap8,
                      for (final s in _suggestions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            onTap: () => _send(s),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                Expanded(child: Text(s, style: context.textTheme.bodyMedium)),
                                Icon(Icons.north_east_rounded, size: 16, color: context.palette.textTertiary),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: list.length + (_sending ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == list.length) return const _TypingBubble();
                    return _Bubble(message: list[i]);
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              decoration: BoxDecoration(
                color: context.palette.surface,
                border: Border(top: BorderSide(color: context.palette.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Ask anything about your day…'),
                    ),
                  ),
                  gap8,
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: _sending ? null : () => _send(),
                    style: IconButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size(48, 48)),
                    icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isUser = message.role == ChatRole.user;
    final bg = isUser
        ? AppColors.primary
        : message.isError
            ? AppColors.error.withValues(alpha: 0.12)
            : p.surface;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser ? null : Border.all(color: message.isError ? AppColors.error.withValues(alpha: 0.3) : p.border),
        ),
        child: SelectableText(
          message.content,
          style: context.textTheme.bodyMedium?.copyWith(
            color: isUser ? Colors.white : (message.isError ? AppColors.error : p.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.palette.border),
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.assistant),
        ),
      ),
    );
  }
}
