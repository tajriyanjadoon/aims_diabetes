import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/chat_conversation_model.dart';
import '../../providers/chat_history_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/chat/conversation_tile.dart';
import '../../widgets/chat/new_chat_sheet.dart';
import '../../widgets/common/state_views.dart';

/// Chat History screen matching Figma `02a · Chat History` (node `124:434`).
///
/// Displays a search bar, `"Start a new chat"` CTA card, and saved
/// conversations grouped into `TODAY`, `YESTERDAY`, and `PREVIOUS 7 DAYS`.
/// Tapping any conversation loads it into [ChatProvider] and pops back to the
/// Chat tab.
class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final history = _readHistory();
      if (history == null) return;
      _searchController.text = history.searchQuery;
      history.loadInitial();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ChatHistoryProvider? _readHistory() {
    try {
      return context.read<ChatHistoryProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  ChatHistoryProvider? _watchHistory(BuildContext context) {
    try {
      return context.watch<ChatHistoryProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  ChatProvider? _readChat() {
    try {
      return context.read<ChatProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  void _openConversation(ChatConversation conversation) {
    _readChat()?.loadConversation(conversation);
    Navigator.of(context).pop();
  }

  List<({String label, List<ChatConversation> items})> _groupConversations(
    List<ChatConversation> items,
  ) {
    final now = DateTime.now().toLocal();
    final today = DateTime(now.year, now.month, now.day);

    final todayList = <ChatConversation>[];
    final yesterdayList = <ChatConversation>[];
    final weekList = <ChatConversation>[];
    final olderList = <ChatConversation>[];

    for (final conv in items) {
      final local = conv.updatedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      final diffDays = today.difference(day).inDays;

      if (diffDays <= 0) {
        todayList.add(conv);
      } else if (diffDays == 1) {
        yesterdayList.add(conv);
      } else if (diffDays <= 7) {
        weekList.add(conv);
      } else {
        olderList.add(conv);
      }
    }

    return <({String label, List<ChatConversation> items})>[
      if (todayList.isNotEmpty) (label: 'TODAY', items: todayList),
      if (yesterdayList.isNotEmpty) (label: 'YESTERDAY', items: yesterdayList),
      if (weekList.isNotEmpty) (label: 'PREVIOUS 7 DAYS', items: weekList),
      if (olderList.isNotEmpty) (label: 'OLDER', items: olderList),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final history = _watchHistory(context);

    final allConversations = history?.conversations ?? const <ChatConversation>[];
    final filtered =
        history?.filteredConversations ?? const <ChatConversation>[];
    final isLoading = history?.isLoading ?? false;
    final hasLoaded = history?.hasLoaded ?? true;
    final errorMessage = history?.errorMessage;
    final searchQuery = history?.searchQuery ?? '';

    final showInitialLoading = isLoading && !hasLoaded && allConversations.isEmpty;
    final showError = errorMessage != null && allConversations.isEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: Column(
          children: [
            _ChatHistoryAppBar(
              onBack: () => Navigator.of(context).maybePop(),
              onNewTap: () => showNewChatSheet(context, fromHistoryScreen: true),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                history: history,
                filtered: filtered,
                searchQuery: searchQuery,
                showInitialLoading: showInitialLoading,
                showError: showError,
                errorMessage: errorMessage,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ChatHistoryProvider? history,
    required List<ChatConversation> filtered,
    required String searchQuery,
    required bool showInitialLoading,
    required bool showError,
    required String? errorMessage,
  }) {
    final colors = context.appColors;

    if (showInitialLoading) {
      return const SkeletonLoader(
        itemCount: 5,
        padding: EdgeInsets.all(AppSpacing.lg),
      );
    }

    if (showError) {
      return ErrorState(
        message: errorMessage!,
        onRetry: () => _readHistory()?.loadInitial(refresh: true),
      );
    }

    final grouped = _groupConversations(filtered);

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () async {
        await _readHistory()?.loadInitial(refresh: true);
      },
      child: ListView(
        key: const Key('chat_history_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          // ── Full-pill Search Bar ──────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: colors.borderSubtle, width: 1.5),
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 2),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: colors.textTertiary,
                ),
                const SizedBox(width: AppSpacing.xs + 1),
                Expanded(
                  child: TextField(
                    key: const Key('chat_history_search_field'),
                    controller: _searchController,
                    onChanged: (value) => _readHistory()?.setSearchQuery(value),
                    style: AppTextStyles.bodyDefault.copyWith(
                      color: colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search conversations',
                      hintStyle: AppTextStyles.bodyDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                    ),
                  ),
                ),
                if (searchQuery.isNotEmpty)
                  GestureDetector(
                    key: const Key('chat_history_search_clear'),
                    onTap: () {
                      _searchController.clear();
                      _readHistory()?.setSearchQuery('');
                    },
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // ── Start a new chat CTA Card ─────────────────────────────────────
          Material(
            color: colors.bgPrimarySubtle,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: InkWell(
              key: const Key('chat_history_start_new_card'),
              onTap: () => showNewChatSheet(context, fromHistoryScreen: true),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colors.bgPrimary,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.add_rounded,
                        size: 22,
                        color: colors.textOnPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Start a new chat',
                            style: AppTextStyles.labelStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Text, voice or scan with Vision AI',
                            style: AppTextStyles.captionDefault.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.textBrand,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // ── Empty or Grouped Conversation Sections ────────────────────────
          if (grouped.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xl),
              child: EmptyState(
                icon: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: colors.textBrand,
                  size: 32,
                ),
                title: searchQuery.trim().isNotEmpty
                    ? 'No matching conversations'
                    : 'No past conversations yet',
                message: searchQuery.trim().isNotEmpty
                    ? 'Try a different search term or start a new chat.'
                    : 'Start a new chat with the AI Assistant and your conversations will appear here.',
              ),
            )
          else
            for (var i = 0; i < grouped.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              Text(
                grouped[i].label,
                style: AppTextStyles.overline.copyWith(
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md - 2,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: colors.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var j = 0; j < grouped[i].items.length; j++) ...[
                      if (j > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSubtle,
                        ),
                      ConversationTile(
                        conversation: grouped[i].items[j],
                        onTap: () => _openConversation(grouped[i].items[j]),
                      ),
                    ],
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _ChatHistoryAppBar extends StatelessWidget {
  const _ChatHistoryAppBar({
    required this.onBack,
    required this.onNewTap,
  });

  final VoidCallback onBack;
  final VoidCallback onNewTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              key: const Key('chat_history_back_button'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(13),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 24,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Chat history',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              key: const Key('chat_history_new_button'),
              onTap: onNewTap,
              borderRadius: BorderRadius.circular(13),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: colors.textBrand,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
