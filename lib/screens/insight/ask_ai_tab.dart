import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/chat_models.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';

class AskAiTab extends StatefulWidget {
  const AskAiTab({super.key});

  @override
  State<AskAiTab> createState() => _AskAiTabState();
}

class _AskAiTabState extends State<AskAiTab> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _drawerOpen = false;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendQuickMessage(AppState state, String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isSendingChat) return;
    FocusScope.of(context).unfocus();
    _scrollToBottom();
    await state.sendChatMessage(text);
    _scrollToBottom();
  }

  Future<void> _sendMessage(AppState state) async {
    final text = _inputController.text.trim();
    if (text.isEmpty || state.isSendingChat) return;
    _inputController.clear();
    await _sendQuickMessage(state, text);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final activeChat = state.activeChat;
    final messages = activeChat?.messages ?? const <ChatMessage>[];
    final sessions = state.validChatSessions;

    // Drawer riwayat dibatasi ketat di dalam container chat
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            children: [
              Column(
                children: [
                  Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        bottom: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: s.aiHistoryTitle,
                          icon: const Icon(Icons.menu, size: 21),
                          color: AppColors.ink,
                          onPressed: () {
                            setState(() => _drawerOpen = !_drawerOpen);
                          },
                        ),
                        Expanded(
                          child: Text(
                            activeChat?.title ?? s.tabAskAi,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: s.aiNewChat,
                          icon: const Icon(Icons.edit_square, size: 19),
                          color: AppColors.ink,
                          onPressed: () {
                            state.startNewChat();
                            setState(() => _drawerOpen = false);
                          },
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    color: AppColors.background,
                    child: Text(
                      s.aiDisclaimer,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (state.lastChatError != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF1F2),
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFFECDD3)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.lastChatError!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF9F1239),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: state.clearChatError,
                            icon: const Icon(Icons.close, size: 16),
                            color: const Color(0xFF9F1239),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: messages.isEmpty
                        ? _ChatWelcomeView(
                            greeting: s.aiGreeting(state.user.name),
                            isId: isId,
                            activeDrinkName: state.activeResult?.name,
                            isDisabled: state.isSendingChat,
                            onSuggestionTap: (text) =>
                                _sendQuickMessage(state, text),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(14),
                            itemCount:
                                messages.length + (state.isSendingChat ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == messages.length) {
                                return Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          isId
                                              ? 'Memproses permintaan...'
                                              : 'Processing request...',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              final msg = messages[index];
                              final isUser = msg.role == ChatRole.user;
                              return Align(
                                alignment: isUser
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 10,
                                  ),
                                  constraints: const BoxConstraints(
                                    maxWidth: 270,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isUser
                                        ? AppColors.ink
                                        : AppColors.background,
                                    borderRadius: BorderRadius.circular(14),
                                    border: isUser
                                        ? null
                                        : Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    msg.text,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.45,
                                      color: isUser
                                          ? AppColors.surface
                                          : AppColors.ink,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 10, 10),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        top: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inputController,
                            enabled: !state.isSendingChat,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendMessage(state),
                            decoration: InputDecoration(
                              hintText: s.aiHint,
                              hintStyle: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(
                                  color: AppColors.ink,
                                  width: 1.3,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: state.isSendingChat
                              ? null
                              : () => _sendMessage(state),
                          icon: state.isSendingChat
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.surface,
                                  ),
                                )
                              : const Icon(Icons.arrow_upward, size: 19),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.ink,
                            disabledBackgroundColor: AppColors.ink.withValues(
                              alpha: 0.45,
                            ),
                            foregroundColor: AppColors.surface,
                            minimumSize: const Size(42, 42),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_drawerOpen)
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => setState(() => _drawerOpen = false),
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.24),
                    ),
                  ),
                ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                top: 0,
                bottom: 0,
                left: _drawerOpen ? 0 : -252,
                width: 244,
                child: ExcludeSemantics(
                  excluding: !_drawerOpen,
                  child: IgnorePointer(
                    ignoring: !_drawerOpen,
                    child: Material(
                      color: AppColors.surface,
                      child: Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            right: BorderSide(
                              color: AppColors.border,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 50,
                              padding: const EdgeInsets.only(
                                left: 14,
                                right: 4,
                              ),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: AppColors.border,
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.aiHistoryTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, size: 19),
                                    color: AppColors.ink,
                                    onPressed: () {
                                      setState(() => _drawerOpen = false);
                                    },
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  state.startNewChat();
                                  setState(() => _drawerOpen = false);
                                },
                                icon: const Icon(Icons.add, size: 17),
                                label: Text(s.aiNewChat),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: sessions.isEmpty
                                  ? Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Text(
                                          s.aiEmptyHistory,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    )
                                  : ListView.separated(
                                      padding: const EdgeInsets.fromLTRB(
                                        8,
                                        0,
                                        8,
                                        12,
                                      ),
                                      itemCount: sessions.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 4),
                                      itemBuilder: (context, index) {
                                        final session = sessions[index];
                                        final isActive =
                                            session.id == activeChat?.id;
                                        return ListTile(
                                          dense: true,
                                          selected: isActive,
                                          selectedTileColor:
                                              AppColors.background,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          title: Text(
                                            session.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: isActive
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          trailing: IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 17,
                                              color: AppColors.textSecondary,
                                            ),
                                            onPressed: () {
                                              state.deleteChatSession(
                                                session.id,
                                              );
                                            },
                                          ),
                                          onTap: () {
                                            state.selectChat(session.id);
                                            setState(() => _drawerOpen = false);
                                          },
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatWelcomeView extends StatelessWidget {
  final String greeting;
  final bool isId;
  final String? activeDrinkName;
  final bool isDisabled;
  final ValueChanged<String> onSuggestionTap;

  const _ChatWelcomeView({
    required this.greeting,
    required this.isId,
    required this.activeDrinkName,
    required this.isDisabled,
    required this.onSuggestionTap,
  });

  List<String> _buildSuggestions() {
    final drinkName = activeDrinkName?.trim() ?? '';
    if (isId) {
      return [
        if (drinkName.isNotEmpty) 'Jelaskan kandungan gula di $drinkName',
        'Berapa batas gula harian saya menurut AHA?',
        'Apa beda total gula dan gula tambahan di label?',
        'Apa saja nama lain gula tersembunyi di komposisi?',
      ];
    }
    return [
      if (drinkName.isNotEmpty) 'Explain the sugar content in $drinkName',
      'What is my daily AHA added sugar limit?',
      'Total sugar vs added sugar on labels?',
      'What are hidden names for added sugar?',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _buildSuggestions();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.water_drop_outlined,
                color: AppColors.surface,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              greeting,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isId
                  ? 'Tanyakan apa saja seputar gula minuman kemasan, cara membaca label gizi, pemanis tersembunyi, atau batas harianmu.'
                  : 'Ask anything about sugar in packaged drinks, nutrition labels, hidden sweeteners, or your daily limit.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: suggestions.map((text) {
                return ActionChip(
                  onPressed: isDisabled ? null : () => onSuggestionTap(text),
                  backgroundColor: AppColors.background,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  label: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
