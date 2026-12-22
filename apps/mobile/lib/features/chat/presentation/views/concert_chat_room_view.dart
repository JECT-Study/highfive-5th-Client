import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/message/chat_top_bar.dart';
import '../../../../shared/widgets/message/message_bubble.dart';
import '../../../../shared/widgets/message/system_message.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../view_models/chat_command_view_model.dart';
import '../view_models/chat_leave_view_model.dart';
import '../view_models/chat_moderation_view_model.dart';
import '../view_models/chat_room_mute_view_model.dart';
import '../widgets/chat_date_separator.dart';
import '../widgets/chat_leave_confirmation.dart';
import '../widgets/chat_room_actions.dart';
import '../widgets/chat_read_boundary.dart';
import '../widgets/chat_status.dart';
import '../widgets/concert_chat_footer.dart';
import '../widgets/concert_chat_participants.dart';

/// roomId는 조회 대상일 뿐이며 세션·참가 권한은 저장소에서 다시 검사한다.
/// Layout: 고정 상단 바, 메시지 ListView 하나, SafeArea 안의 역할별 하단.
class ConcertChatRoomView extends ConsumerStatefulWidget {
  const ConcertChatRoomView({
    super.key,
    required this.roomId,
    required this.onBack,
    this.onMembers,
    this.onLeft,
    this.showParticipants = false,
    this.demoControls,
  });

  final String roomId;
  final VoidCallback onBack;
  final VoidCallback? onMembers;
  final VoidCallback? onLeft;
  final bool showParticipants;
  final Widget? demoControls;

  @override
  ConsumerState<ConcertChatRoomView> createState() =>
      _ConcertChatRoomViewState();
}

class _ConcertChatRoomViewState extends ConsumerState<ConcertChatRoomView> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _bubbles = <String, GlobalKey>{};

  /// 사용할 수 없는 단어로 거절된 글. 입력창에 그대로 남아 있는 동안 오류로 표시한다.
  String? _rejectedText;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadOlderIfNeeded);
    _draft.addListener(_clearRejectedText);
  }

  void _clearRejectedText() {
    if (_rejectedText != null && _draft.text != _rejectedText) {
      setState(() => _rejectedText = null);
    }
  }

  void _loadOlderIfNeeded() {
    if (!mounted || !_scroll.hasClients || _scroll.position.extentAfter > 200) {
      return;
    }
    if (ref.read(chatRoomProvider(widget.roomId)).asData?.value.hasOlder !=
        true) {
      return;
    }
    final history = chatHistoryProvider(widget.roomId);
    if (!ref.read(history).hasError) ref.read(history.notifier).loadOlder();
  }

  @override
  void didUpdateWidget(ConcertChatRoomView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roomId != widget.roomId) {
      _clearDraft();
      _bubbles.clear();
    }
  }

  void _clearDraft() => _draft.clear();

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 방 정보가 없는 로딩·오류 화면의 상단 바. 성공 화면은 ChatTopBar를 그대로 쓴다.
  PreferredSizeWidget _fallbackTopBar() => AppTopBar(
    leading: AppIconButton(
      icon: const AppIcon(AppIcons.arrowBack),
      tooltip: '뒤로',
      onPressed: widget.onBack,
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(chatRepositoryProvider, (previous, next) {
      if (!identical(previous, next)) _clearDraft();
    });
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
    final snapshot = ref.watch(chatRoomProvider(widget.roomId));
    final command = ref.watch(chatCommandProvider);
    final repository = ref.watch(chatRepositoryProvider);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final page = snapshot.when(
      skipLoadingOnReload: false,
      loading: () => Scaffold(
        appBar: _fallbackTopBar(),
        body: const SafeArea(top: false, child: LoadingView()),
      ),
      error: (error, stack) => Scaffold(
        appBar: _fallbackTopBar(),
        body: SafeArea(
          top: false,
          child: ErrorView(
            message:
                error is ChatException && error.reason == ChatFailure.forbidden
                ? '이 대화에 참여할 권한이 없어요.'
                : '채팅방을 불러오지 못했어요. 다시 시도해 주세요.',
            actionLabel: '다시 시도',
            actionKey: const ValueKey('concert_chat_retry'),
            onAction: () => ref.invalidate(chatRoomProvider(widget.roomId)),
          ),
        ),
      ),
      data: (room) {
        if (room.kind != ChatRoomKind.performance || repository == null) {
          return const Scaffold(
            body: SafeArea(child: Center(child: Text('공연 채팅방에 참여할 수 없어요.'))),
          );
        }
        if (widget.showParticipants) {
          // Figma 1332:4123: 투명 경로 위에서 방을 dim 처리하고 오른쪽 패널만 그린다.
          return Align(
            alignment: Alignment.centerRight,
            child: ConcertChatParticipants(
              room: room,
              onClose: widget.onBack,
              membersByTeam: {
                if (room.participants.isEmpty &&
                    ref.watch(chatBandMembersLoaderProvider) != null)
                  for (final team in room.teams)
                    team.id: ref.watch(chatBandMembersProvider(team.id)),
              },
              onRetryTeam: (id) => ref.invalidate(chatBandMembersProvider(id)),
            ),
          );
        }
        final history = ref.watch(chatHistoryProvider(room.id));
        final leave = ref.watch(chatLeaveProvider(room.id));
        final moderation = ref.watch(chatModerationProvider(room.id));
        final muting = ref.watch(chatRoomMuteProvider);
        void confirmLeave() => confirmChatRoomLeave(
          context,
          ref,
          roomId: room.id,
          isCurrentRoom: () =>
              widget.roomId == room.id &&
              identical(repository, ref.read(chatRepositoryProvider)),
          onLeft: widget.onLeft ?? widget.onBack,
        );
        final messageIds = {for (final message in room.messages) message.id};
        _bubbles.removeWhere((id, _) => !messageIds.contains(id));
        if (room.hasOlder) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _loadOlderIfNeeded(),
          );
        }
        return Scaffold(
          appBar: ChatTopBar(
            type: ChatTopBarType.jointPerformanceChat,
            textScaler: MediaQuery.textScalerOf(context),
            title: room.target.title,
            subtitles: [
              '대표자 채팅',
              if (room.participants.isEmpty)
                '참여 팀 ${room.teams.length}팀'
              else
                '참여 ${room.participants.length}명',
            ],
            backTooltip: '뒤로',
            onBack: widget.onBack,
            moreTooltip: '더보기',
            onMore: leave.isLoading || moderation.isLoading || muting
                ? null
                : () => showChatRoomActions(
                    context,
                    ref,
                    room: room,
                    isSameRoom: () => widget.roomId == room.id,
                    onLeave: confirmLeave,
                  ),
            membersTooltip: '참여자 보기',
            onMembers: widget.onMembers,
          ),
          body: Column(
            key: const ValueKey('concert_chat_room'),
            children: [
              if (!keyboardOpen && widget.demoControls != null)
                SafeArea(
                  top: false,
                  bottom: false,
                  child: widget.demoControls!,
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, available) {
                    final footerLimit = available.maxHeight * .75;
                    return Column(
                      children: [
                        // Figma 1608:9330: 짧은 대화는 상단부터, 긴 대화는 최신 메시지부터 보인다.
                        Expanded(
                          child: SafeArea(
                            top: false,
                            bottom: false,
                            child: ChatReadBoundary(
                              roomId: room.id,
                              observedRows: _bubbles,
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: ListView(
                                  key: const ValueKey('concert_chat_messages'),
                                  controller: _scroll,
                                  reverse: true,
                                  shrinkWrap: true,
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.x5,
                                    AppSpacing.x4_5,
                                    AppSpacing.x5,
                                    AppSpacing.x5,
                                  ),
                                  // 오래된 순서로 만든 뒤 reverse 목록에 맞춰 뒤집는다.
                                  children: [
                                    ..._timeline(room).reversed,
                                    if (room.hasOlder && history.hasError)
                                      ChatStatus(
                                        error: history.error!,
                                        onRetry: () => ref
                                            .read(
                                              chatHistoryProvider(room.id)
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
                        // 입력창은 키보드 위에 고정하고, 긴 안내·밴드 목록은 안에서 스크롤한다.
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: footerLimit),
                          child: ConcertChatFooter(
                            canSend: room.access.canSend,
                            invalid: _rejectedText != null,
                            controls: [
                              if (_rejectedText != null)
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.x5,
                                  ),
                                  child: ChatForbiddenWordNotice(
                                    key: ValueKey(
                                      'concert_chat_forbidden_word',
                                    ),
                                  ),
                                ),
                              if (command.error case final error?
                                  when !(error is ChatException &&
                                      error.reason ==
                                          ChatFailure.forbiddenWord))
                                ChatStatus(
                                  key: const ValueKey(
                                    'concert_chat_send_error',
                                  ),
                                  error: error,
                                ),
                              if (leave.hasError)
                                ChatStatus(
                                  error: leave.error!,
                                  fallbackMessage:
                                      '채팅방에서 나가지 못했어요. 다시 시도해 주세요.',
                                  onRetry: room.access.canLeave
                                      ? confirmLeave
                                      : null,
                                ),
                            ],
                            controller: _draft,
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
                                    final submitted = _draft.text;
                                    final sent = await ref
                                        .read(chatCommandProvider.notifier)
                                        .send(
                                          room.id,
                                          submitted,
                                          expectedRevision:
                                              room.access.roleRevision,
                                        );
                                    if (!mounted ||
                                        widget.roomId != room.id ||
                                        !identical(
                                          repository,
                                          ref.read(chatRepositoryProvider),
                                        )) {
                                      return;
                                    }
                                    if (!sent) {
                                      final failure = ref
                                          .read(chatCommandProvider)
                                          .error;
                                      if (failure is ChatException &&
                                          failure.reason ==
                                              ChatFailure.forbiddenWord) {
                                        // Figma 2640:33091: 글은 남기고 입력창과 바로 위 안내로 알린다.
                                        setState(
                                          () => _rejectedText = submitted,
                                        );
                                      }
                                    } else if (repository.roleRevision ==
                                            room.access.roleRevision &&
                                        _draft.text == submitted) {
                                      _draft.clear();
                                    }
                                  },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    return AppToastInset(bottom: ConcertChatFooter.composerHeight, child: page);
  }

  static const _roomRules = '대표자만 메시지를 보낼 수 있고, 팀원은 읽기만 해요.';

  /// 보낼 수 있는 대표자에게만 붙인다. 입력창 위에 고정하지 않고 대화 처음에 한 번 보인다.
  static const _leaderRules = '$_roomRules\n확정된 내용은 정보, 피드, 일정 탭에 기록해 주세요.';

  Widget _openingNotices(ChatRoom room) {
    final joins = room.joins.where((join) => join.afterMessageId == null);
    final joinWithRules = room.access.canSend && !room.hasOlder
        ? joins.lastOrNull
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.x5,
      children: [
        for (final join in joins)
          _joinNotice(join, includeRules: identical(join, joinWithRules)),
        if (!room.hasOlder && joinWithRules == null)
          SystemMessage(
            message: room.access.canSend ? _leaderRules : _roomRules,
            width: 317,
          ),
      ],
    );
  }

  /// 대화 중의 합류는 서버·저장소가 기록한 위치에 그대로 표시한다.
  List<Widget> _timeline(ChatRoom room) => [
    _openingNotices(room),
    for (final (index, message) in room.messages.indexed) ...[
      if (ChatDateSeparator.startsDay(room.messages, index))
        ChatDateSeparator(sentAt: message.sentAt),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.x5),
        child: KeyedSubtree(
          key: _bubbles.putIfAbsent(message.id, GlobalKey.new),
          child: message.kind != ChatMessageKind.text
              ? SystemMessage(
                  key: ValueKey('concert_message_${message.id}'),
                  message: message.text,
                )
              : _textBubble(room, message),
        ),
      ),
      for (final join in room.joins)
        if (join.afterMessageId == message.id)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.x5),
            child: _joinNotice(join),
          ),
    ],
  ];

  Widget _textBubble(ChatRoom room, ChatMessage message) {
    final sent = room.isMine(message);
    return MessageBubble(
      key: ValueKey('concert_message_${message.id}'),
      concert: true,
      direction: sent
          ? MessageBubbleDirection.sent
          : MessageBubbleDirection.received,
      message: message.text,
      senderName: sent ? null : message.authorName,
      bandLabel: _bandLabel(room, message),
      time: _time(message.sentAt),
    );
  }

  /// 두 팀 모두의 대표자가 보내면 두 팀 이름을 함께 표시한다 (예: "블루노트, 레드락 대표").
  String? _bandLabel(ChatRoom room, ChatMessage message) {
    final teamIds = message.teamIds;
    if (teamIds.any(room.viewer.teamIds.contains)) return null;
    final names = [
      for (final id in teamIds)
        ?room.teams.where((team) => team.id == id).firstOrNull?.name,
    ];
    return names.isEmpty ? null : '${names.join(', ')} 대표';
  }

  Widget _joinNotice(ConcertTeamJoin join, {bool includeRules = false}) {
    final name = join.team.name.trim();
    final last = name.runes.lastOrNull;
    // 한글은 종성 유무로 조사를 고르고, 영문·숫자 등의 발음은 추측하지 않는다.
    final subject = switch (last) {
      null => '팀이',
      >= 0xac00 && <= 0xd7a3 => (last - 0xac00) % 28 == 0 ? '$name가' : '$name이',
      _ => '$name 팀이',
    };
    final message =
        '$subject 합류했어요. ${name.isEmpty ? '팀' : '$name 팀'} '
        '${join.memberCount}명이 들어왔어요.';
    return SystemMessage(
      key: ValueKey('concert_join_${join.team.id}'),
      // 합류 안내는 실제 밴드명에 따라 필요한 폭을 쓰고, 화면 양쪽 여백 안에서 줄바꿈한다.
      message: includeRules ? '$message\n$_leaderRules' : message,
    );
  }

  String _time(DateTime time) {
    final local = time.toLocal();
    final period = local.hour < 12 ? '오전' : '오후';
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$period$hour:${local.minute.toString().padLeft(2, '0')}';
  }
}
