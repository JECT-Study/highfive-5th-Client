import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/message/chat_top_bar.dart';
import '../../../../shared/widgets/message/message_bubble.dart';
import '../../../../shared/widgets/message/message_input_bar.dart';
import '../../../../shared/widgets/message/post_link_bar.dart';
import '../../../../shared/widgets/message/system_message.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../view_models/chat_command_view_model.dart';
import '../view_models/chat_leave_view_model.dart';
import '../view_models/chat_moderation_view_model.dart';
import '../view_models/chat_room_mute_view_model.dart';
import '../widgets/chat_date_separator.dart';
import '../widgets/chat_read_boundary.dart';
import '../widgets/chat_leave_confirmation.dart';
import '../widgets/chat_read_only_notice.dart';
import '../widgets/chat_room_actions.dart';
import '../widgets/chat_status.dart';

/// Layout: 상단 바/공고 띠, 메시지 ListView 하나, SafeArea 안의 입력창.
/// 문의 결정과 결과는 composition에서 주입하며 권한은 저장소가 판단한다.
/// 메시지는 최신 쪽부터 받고, 위로 스크롤하면 더 오래된 메시지를 불러온다.
class ChatRoomView extends ConsumerStatefulWidget {
  const ChatRoomView({
    super.key,
    required this.roomId,
    required this.onBack,
    this.onViewPost,
    this.postDetails,
    this.onMore,
    this.onLeft,
    this.demoControls,
    this.decisionBuilder,
    this.resultBuilder,
    this.commandStatus,
  });
  final String roomId;
  final VoidCallback onBack;
  final ValueChanged<InquiryTarget>? onViewPost;
  final List<String>? postDetails;
  final VoidCallback? onMore;
  final VoidCallback? onLeft;
  final Widget? demoControls;
  final Widget Function(BuildContext, ChatRoom)? decisionBuilder;
  final Widget Function(BuildContext, ChatRoom)? resultBuilder;
  final Widget? commandStatus;

  @override
  ConsumerState<ChatRoomView> createState() => _ChatRoomViewState();
}

class _ChatRoomViewState extends ConsumerState<ChatRoomView> {
  final _input = TextEditingController();

  /// 상대가 나간 방의 비활성 입력창. 보내지 못한 초안 대신 안내 문구가 보이도록 비워 둔다.
  final _closedInput = TextEditingController();
  final _scroll = ScrollController();
  final _messageRows = <String, GlobalKey>{};

  /// 사용할 수 없는 단어로 거절된 글. 입력창에 그대로 남아 있는 동안 오류로 표시한다.
  String? _rejectedText;

  /// 가장 오래된 메시지까지 이만큼 남으면 더 불러온다.
  static const _olderThreshold = 200.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadOlderIfNeeded);
    _input.addListener(_clearRejectedText);
  }

  void _clearRejectedText() {
    if (_rejectedText != null && _input.text != _rejectedText) {
      setState(() => _rejectedText = null);
    }
  }

  /// 목록이 뒤집혀 있어 스크롤 끝이 가장 오래된 메시지다.
  /// 실패한 뒤에는 '다시 시도'로만 다시 부른다.
  void _loadOlderIfNeeded() {
    if (!mounted || !_scroll.hasClients) return;
    final room = ref.read(chatRoomProvider(widget.roomId)).value;
    if (room == null || !room.hasOlder) return;
    if (_scroll.position.extentAfter > _olderThreshold) return;
    final history = chatHistoryProvider(widget.roomId);
    if (ref.read(history).hasError) return;
    ref.read(history.notifier).loadOlder();
  }

  @override
  void didUpdateWidget(ChatRoomView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roomId != widget.roomId) {
      _messageRows.clear();
      _clearDraft();
    }
  }

  void _clearDraft() => _input.clear();

  Future<void> _back() async {
    final route = ModalRoute.of(context);
    if (route?.isCurrent != true) return;
    final draft = _input.text;
    if (draft.trim().isEmpty || ref.read(chatCommandProvider).isLoading) {
      widget.onBack();
      return;
    }
    final roomId = widget.roomId;
    final discard = await showAppDialog(
      context,
      title: '작성 중인 메시지를 버릴까요?',
      message: '아직 전송하지 않은 내용은 저장되지 않아요.',
      cancelLabel: '계속 작성',
      confirmLabel: '버리기',
      destructive: true,
      raisedSurface: true,
    );
    if (!discard ||
        !mounted ||
        route?.isCurrent != true ||
        widget.roomId != roomId ||
        _input.text != draft) {
      return;
    }
    _clearDraft();
    widget.onBack();
  }

  @override
  void dispose() {
    _input.dispose();
    _closedInput.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 방 정보가 없는 로딩·오류 화면의 상단 바. 성공 화면은 ChatTopBar를 그대로 쓴다.
  PreferredSizeWidget _fallbackTopBar() => AppTopBar(
    leading: AppIconButton(
      icon: const AppIcon(AppIcons.arrowBack),
      tooltip: '뒤로',
      onPressed: _back,
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(chatRepositoryProvider, (_, _) => _clearDraft());
    ref.listen(chatRoomProvider(widget.roomId), (previous, next) {
      final before = previous?.value?.access;
      final after = next.value?.access;
      if (before != null &&
          after != null &&
          (before.roleRevision != after.roleRevision ||
              (before.canSend && !after.canSend))) {
        _clearDraft();
      }
    });
    final repository = ref.watch(chatRepositoryProvider);
    final roomState = ref.watch(chatRoomProvider(widget.roomId));
    final command = ref.watch(chatCommandProvider);
    final commandError = command.error;
    final leave = ref.watch(chatLeaveProvider(widget.roomId));
    final moderation = ref.watch(chatModerationProvider(widget.roomId));
    final muting = ref.watch(chatRoomMuteProvider);
    final history = ref.watch(chatHistoryProvider(widget.roomId));
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final page = roomState.when(
      loading: () => Scaffold(
        appBar: _fallbackTopBar(),
        body: const SafeArea(top: false, child: LoadingView()),
      ),
      error: (error, _) => Scaffold(
        appBar: _fallbackTopBar(),
        body: SafeArea(
          top: false,
          child: Center(
            child: ChatStatus(
              error: error,
              onRetry: repository == null
                  ? null
                  : () => ref.invalidate(chatRoomProvider(widget.roomId)),
            ),
          ),
        ),
      ),
      data: (room) {
        final messageIds = room.messages.map((message) => message.id).toSet();
        _messageRows.removeWhere((id, _) => !messageIds.contains(id));
        final host = room.isHostSide;
        final canLeave = room.access.canLeave && repository != null;
        void confirmLeave() => confirmChatRoomLeave(
          context,
          ref,
          roomId: room.id,
          isCurrentRoom: () =>
              widget.roomId == room.id &&
              identical(repository, ref.read(chatRepositoryProvider)),
          onLeft: widget.onLeft ?? widget.onBack,
        );
        if (room.hasOlder) {
          // 받은 쪽이 화면을 다 채우지 못하면 스크롤 없이도 이어서 불러온다.
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _loadOlderIfNeeded(),
          );
        }
        return Scaffold(
          appBar: ChatTopBar(
            type: ChatTopBarType.chat,
            title: host ? room.target.applicant.name : room.target.host.name,
            subtitles: widget.demoControls == null ? const [] : const ['FAKE'],
            inquiryDirection: host
                ? InquiryDirection.received
                : InquiryDirection.sent,
            backTooltip: '뒤로',
            onBack: _back,
            moreTooltip: '더보기',
            onMore: leave.isLoading || moderation.isLoading || muting
                ? null
                : widget.onMore ??
                      () => showChatRoomActions(
                        context,
                        ref,
                        room: room,
                        isSameRoom: () => widget.roomId == room.id,
                        onLeave: confirmLeave,
                        onBlocked: widget.onLeft ?? widget.onBack,
                      ),
          ),
          body: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!keyboardOpen && room.decision != null)
                  PostLinkBar(
                    title: room.target.title,
                    details: widget.postDetails ?? room.target.details,
                    actionLabel: '공고 보기',
                    showAction: widget.onViewPost != null,
                    onTap: widget.onViewPost == null
                        ? null
                        : () => widget.onViewPost!(room.target),
                  ),
                if (!keyboardOpen && widget.demoControls != null)
                  widget.demoControls!,
                if (!keyboardOpen &&
                    room.access.canDecide &&
                    widget.decisionBuilder != null)
                  widget.decisionBuilder!(context, room),
                Expanded(
                  child: _Conversation(
                    notices: [
                      if (commandError != null &&
                          !(commandError is ChatException &&
                              (commandError.reason ==
                                      ChatFailure.forbiddenWord ||
                                  (room.counterpartLeft &&
                                      commandError.reason ==
                                          ChatFailure.counterpartLeft))))
                        ChatStatus(
                          error: commandError,
                          fallbackMessage: '메시지 전송을 확인하지 못했어요. 대화를 확인해 주세요.',
                        ),
                      if (leave.hasError)
                        ChatStatus(
                          error: leave.error!,
                          fallbackMessage: '채팅방에서 나가지 못했어요. 다시 시도해 주세요.',
                          onRetry: canLeave ? confirmLeave : null,
                        ),
                      if (widget.commandStatus != null) widget.commandStatus!,
                      if (_rejectedText != null)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.x5,
                            AppSpacing.x2,
                            AppSpacing.x5,
                            0,
                          ),
                          child: ChatForbiddenWordNotice(
                            key: ValueKey('chat_forbidden_word'),
                          ),
                        ),
                    ],
                    child: ChatReadBoundary(
                      roomId: room.id,
                      observedRows: _messageRows,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ListView(
                          key: const ValueKey('chat_messages'),
                          controller: _scroll,
                          reverse: true,
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(AppSpacing.x5),
                          children: [
                            for (final (index, message)
                                in room.messages.indexed.toList().reversed) ...[
                              if (widget.resultBuilder != null &&
                                  message.id == room.decisionAfterMessageId)
                                if (message.kind == ChatMessageKind.rejection)
                                  _observedRow(
                                    message,
                                    widget.resultBuilder!(context, room),
                                  )
                                else
                                  widget.resultBuilder!(context, room),
                              // 거절 SYSTEM 메시지는 위의 결과 카드가 대신한다.
                              if (message.kind == ChatMessageKind.rejection)
                                const SizedBox.shrink()
                              else if (message.kind != ChatMessageKind.text)
                                _observedRow(
                                  message,
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.x5,
                                    ),
                                    child: SystemMessage(
                                      key: ValueKey(message.id),
                                      message: message.text,
                                    ),
                                  ),
                                )
                              else
                                _observedRow(
                                  message,
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.x5,
                                    ),
                                    child: _textMessage(room, message),
                                  ),
                                ),
                              // 뒤집힌 목록이라 메시지 다음 자리가 화면에서는 위다.
                              if (ChatDateSeparator.startsDay(
                                room.messages,
                                index,
                              ))
                                ChatDateSeparator(sentAt: message.sentAt),
                            ],
                            // 더 오래된 메시지가 남아 있으면 여기는 대화의 시작이 아니다.
                            if (!room.hasOlder) ...[
                              if (widget.resultBuilder != null &&
                                  room.decisionAfterMessageId == null)
                                widget.resultBuilder!(context, room),
                              SystemMessage(
                                message: room.decision == null
                                    ? '밴드 프로필에서 문의를 시작했어요.'
                                    : '${room.target.title}에 문의를 시작했어요.',
                              ),
                            ] else if (history.hasError)
                              ChatStatus(
                                key: const ValueKey('chat_older_error'),
                                error: history.error!,
                                onRetry: () => ref
                                    .read(
                                      chatHistoryProvider(widget.roomId)
                                          .notifier,
                                    )
                                    .loadOlder(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.x5,
                    vertical: keyboardOpen ? AppSpacing.x1_5 : AppSpacing.x5,
                  ),
                  child: room.counterpartLeft
                      // Figma 1190:10520: 전송 버튼 없는 비활성 입력창. 남은 초안 대신 안내 문구를 보인다.
                      ? MessageInputBar(
                          key: const ValueKey('inquiry_chat_counterpart_left'),
                          controller: _closedInput,
                          hintText: '메세지를 보낼 수 없는 채팅방이에요.',
                          sendLabel: '보내기',
                          onSend: null,
                          enabled: false,
                          disabledIndicator: const SizedBox.shrink(),
                        )
                      : !room.access.canSend
                      ? const ChatReadOnlyNotice(
                          key: ValueKey('inquiry_chat_read_only'),
                        )
                      : Semantics(
                          label: '메시지 입력',
                          child: MessageInputBar(
                            key: const ValueKey('chat_input'),
                            controller: _input,
                            hintText: '궁금한 점을 입력해 주세요.',
                            sendLabel: '보내기',
                            sending: command.isLoading,
                            invalid: _rejectedText != null,
                            onSend: command.isLoading
                                ? null
                                : () async {
                                    if (!mounted ||
                                        widget.roomId != room.id ||
                                        !identical(
                                          repository,
                                          ref.read(chatRepositoryProvider),
                                        )) {
                                      return;
                                    }
                                    final text = _input.text;
                                    final sent = await ref
                                        .read(chatCommandProvider.notifier)
                                        .send(
                                          room.id,
                                          text,
                                          expectedRevision:
                                              room.access.roleRevision,
                                        );
                                    if (!sent && context.mounted) {
                                      final failure = ref
                                          .read(chatCommandProvider)
                                          .error;
                                      if (failure case ChatException(
                                        reason: ChatFailure.forbiddenWord,
                                      )) {
                                        // Figma 2640:33091: 글은 남기고 입력창과 바로 위 안내로 알린다.
                                        setState(() => _rejectedText = text);
                                      }
                                    }
                                    if (sent &&
                                        mounted &&
                                        widget.roomId == room.id &&
                                        identical(
                                          repository,
                                          ref.read(chatRepositoryProvider),
                                        ) &&
                                        repository!.roleRevision ==
                                            room.access.roleRevision &&
                                        _input.text == text) {
                                      _input.clear();
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            if (mounted && _scroll.hasClients) {
                                              _scroll.jumpTo(0);
                                            }
                                          });
                                    }
                                  },
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return ValueListenableBuilder(
      valueListenable: _input,
      child: AppToastInset(
        bottom: AppInputTokens.height + AppSpacing.x5,
        child: page,
      ),
      builder: (context, value, child) => PopScope(
        canPop: command.isLoading || value.text.trim().isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: child!,
      ),
    );
  }

  Widget _observedRow(ChatMessage message, Widget child) => KeyedSubtree(
    key: _messageRows.putIfAbsent(message.id, GlobalKey.new),
    child: child,
  );

  Widget _textMessage(ChatRoom room, ChatMessage message) {
    final right = room.isMine(message);
    final authorship = switch (room.viewer.userId) {
      null => '메시지',
      final userId => message.authorId == userId ? '내가 보냄' : '받은 메시지',
    };
    return Align(
      alignment: right ? Alignment.centerRight : Alignment.centerLeft,
      child: Semantics(
        key: ValueKey('chat_author_${message.id}'),
        label: '${message.authorName}, $authorship',
        child: Column(
          crossAxisAlignment: right
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // sent 말풍선은 이름을 숨긴다. 밴드 기준 오른쪽 정렬이어도
            // 읽기 전용 팀원은 작성자를 알아야 하므로 이름을 바깥에 표시한다.
            if (right && !room.access.canSend)
              Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.x2_5,
                  right: AppSpacing.x2_5,
                  bottom: AppSpacing.x1,
                ),
                child: Text(
                  message.authorName,
                  style: context.textStyles.caption1Regular.copyWith(
                    color: context.colors.labelStrong,
                  ),
                ),
              ),
            MessageBubble(
              key: ValueKey(message.id),
              direction: right
                  ? MessageBubbleDirection.sent
                  : MessageBubbleDirection.received,
              message: message.text,
              senderName: room.access.canSend ? null : message.authorName,
              time: _koreanTime(message.sentAt),
            ),
          ],
        ),
      ),
    );
  }
}

String _koreanTime(DateTime sentAt) {
  final local = sentAt.toLocal();
  final hour = local.hour % 12;
  return '${local.hour < 12 ? '오전' : '오후'}'
      '${hour == 0 ? 12 : hour}:${local.minute.toString().padLeft(2, '0')}';
}

/// 입력창에 필요한 높이를 먼저 확보하고, 긴 오류 안내는 남은 공간 안에서만 스크롤한다.
class _Conversation extends StatelessWidget {
  const _Conversation({required this.notices, required this.child});

  final List<Widget> notices;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, available) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        if (notices.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: available.maxHeight * .75),
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: notices,
              ),
            ),
          ),
      ],
    ),
  );
}
