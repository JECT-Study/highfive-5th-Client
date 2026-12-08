import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_icon.dart';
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
import '../widgets/chat_leave_confirmation.dart';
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
  String? _senderBandId;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadOlderIfNeeded);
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

  void _clearDraft() {
    _senderBandId = null;
    _draft.clear();
  }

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
    return snapshot.when(
      skipLoadingOnReload: false,
      loading: () =>
          Scaffold(appBar: _fallbackTopBar(), body: const LoadingView()),
      error: (error, stack) => Scaffold(
        appBar: _fallbackTopBar(),
        body: ErrorView(
          message:
              error is ChatException && error.reason == ChatFailure.forbidden
              ? '이 대화에 참여할 권한이 없어요.'
              : '채팅방을 불러오지 못했어요. 다시 시도해 주세요.',
          actionLabel: '다시 시도',
          actionKey: const ValueKey('concert_chat_retry'),
          onAction: () => ref.invalidate(chatRoomProvider(widget.roomId)),
        ),
      ),
      data: (room) {
        if (room.kind != ChatRoomKind.performance || repository == null) {
          return const Scaffold(
            body: Center(child: Text('공연 채팅방에 참여할 수 없어요.')),
          );
        }
        if (widget.showParticipants) {
          // Figma 1332:4123: 투명 경로 위에서 방을 dim 처리하고 오른쪽 패널만 그린다.
          return Align(
            alignment: Alignment.centerRight,
            child: ConcertChatParticipants(room: room, onClose: widget.onBack),
          );
        }
        final history = ref.watch(chatHistoryProvider(room.id));
        final leave = ref.watch(chatLeaveProvider(room.id));
        void confirmLeave() => confirmChatRoomLeave(
          context,
          ref,
          roomId: room.id,
          isCurrentRoom: () =>
              widget.roomId == room.id &&
              identical(repository, ref.read(chatRepositoryProvider)),
          onLeft: widget.onLeft ?? widget.onBack,
        );
        final chooseBand =
            room.access.canSend && room.access.senderBandRequired;
        final leadersProvider = chatLeaderBandIdsProvider(
          room.access.roleRevision,
        );
        final leaders = chooseBand ? ref.watch(leadersProvider) : null;
        final teams = [
          if (leaders case AsyncData(isLoading: false, value: final leaderIds))
            for (final team in room.teams)
              if (room.viewer.teamIds.contains(team.id) &&
                  leaderIds.contains(team.id))
                team,
        ];
        final sender = switch (teams) {
          [final team] => team.id,
          _ when teams.any((team) => team.id == _senderBandId) => _senderBandId,
          _ => null,
        };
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
            moreTooltip: '채팅방 나가기',
            showMore: room.access.canLeave,
            onMore: room.access.canLeave && !leave.isLoading
                ? confirmLeave
                : null,
            membersTooltip: '참여자 보기',
            onMembers: widget.onMembers,
          ),
          body: Column(
            key: const ValueKey('concert_chat_room'),
            children: [
              if (MediaQuery.viewInsetsOf(context).bottom == 0 &&
                  widget.demoControls != null)
                widget.demoControls!,
              // Figma 1608:9330: 짧은 대화는 상단부터, 긴 대화는 최신 메시지부터 보인다.
              Expanded(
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
                      padding: const EdgeInsets.all(AppSpacing.x5),
                      // 오래된 순서로 만든 뒤 reverse 목록에 맞춰 뒤집는다.
                      children: [
                        ..._timeline(room).reversed,
                        if (room.hasOlder && history.hasError)
                          ChatStatus(
                            error: history.error!,
                            onRetry: () => ref
                                .read(chatHistoryProvider(room.id).notifier)
                                .loadOlder(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (command.error case final error?
                  when !(chooseBand &&
                      error is ChatException &&
                      error.reason == ChatFailure.senderBandRequired))
                ChatStatus(
                  key: const ValueKey('concert_chat_send_error'),
                  error: error,
                ),
              if (leave.hasError)
                ChatStatus(
                  error: leave.error!,
                  fallbackMessage: '채팅방에서 나가지 못했어요. 다시 시도해 주세요.',
                  onRetry: room.access.canLeave ? confirmLeave : null,
                ),
              if (chooseBand)
                if (leaders!.isLoading)
                  const LinearProgressIndicator()
                else if (leaders.hasError)
                  ChatStatus(
                    error: leaders.error!,
                    onRetry: () => ref.invalidate(leadersProvider),
                  )
                else if (teams.isEmpty)
                  ErrorView(
                    message: '이 공연에서 메시지를 보낼 수 있는 대표 밴드가 없어요.',
                    actionLabel: '대표 권한 다시 확인',
                    onAction: () => ref.invalidate(leadersProvider),
                  )
                else if (teams.length > 1)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight:
                          (MediaQuery.sizeOf(context).height -
                              MediaQuery.viewInsetsOf(context).bottom) /
                          4,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.x5,
                      ),
                      child: AppChipGroup(
                        title: '보낼 밴드',
                        labels: [for (final team in teams) team.name],
                        selectedIndexes: {
                          for (final (index, team) in teams.indexed)
                            if (team.id == sender) index,
                        },
                        onTap: command.isLoading
                            ? null
                            : (index) => setState(
                                () => _senderBandId = teams[index].id,
                              ),
                      ),
                    ),
                  ),
              ConcertChatFooter(
                canSend: room.access.canSend,
                controller: _draft,
                onSend: command.isLoading || (chooseBand && sender == null)
                    ? null
                    : () async {
                        if (!mounted ||
                            widget.roomId != room.id ||
                            (chooseBand &&
                                !identical(
                                  leaders,
                                  ref.read(leadersProvider),
                                )) ||
                            (teams.length > 1 && sender != _senderBandId) ||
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
                              expectedRevision: room.access.roleRevision,
                              bandId: sender,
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
                          final failure = ref.read(chatCommandProvider).error;
                          if (sender != null &&
                              failure is ChatException &&
                              failure.reason == ChatFailure.forbidden) {
                            ref.invalidate(leadersProvider);
                          }
                        } else if (repository.roleRevision ==
                                room.access.roleRevision &&
                            _draft.text == submitted) {
                          _draft.clear();
                        }
                      },
              ),
            ],
          ),
        );
      },
    );
  }

  /// 합류 안내는 저장소가 기록한 대화 위치에 둔다. 첫 합류는 규칙 안내보다 먼저 보인다.
  List<Widget> _timeline(ChatRoom room) => [
    for (final join in room.joins)
      if (join.afterMessageId == null) _joinNotice(join, first: true),
    if (!room.hasOlder)
      const SystemMessage(message: '대표자만 메시지를 보낼 수 있고, 팀원은 읽기만 해요.'),
    for (final message in room.messages) ...[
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
        if (join.afterMessageId == message.id) _joinNotice(join, first: false),
    ],
  ];

  Widget _textBubble(ChatRoom room, ChatMessage message) {
    final sent = room.isMine(message);
    return MessageBubble(
      key: ValueKey('concert_message_${message.id}'),
      direction: sent
          ? MessageBubbleDirection.sent
          : MessageBubbleDirection.received,
      message: message.text,
      senderName: sent ? null : message.authorName,
      bandLabel: _bandLabel(room, message),
      time: _time(message.sentAt),
    );
  }

  String? _bandLabel(ChatRoom room, ChatMessage message) {
    if (room.viewer.teamIds.contains(message.teamId)) return null;
    final team = room.teams
        .where((team) => team.id == message.teamId)
        .firstOrNull;
    return team == null ? null : '${team.name} 대표';
  }

  Widget _joinNotice(ConcertTeamJoin join, {required bool first}) => Padding(
    key: ValueKey('concert_join_${join.team.id}'),
    padding: first
        ? const EdgeInsets.only(bottom: AppSpacing.x4)
        : const EdgeInsets.only(top: AppSpacing.x5),
    child: SystemMessage(
      message:
          '${join.team.name}가 합류했어요. ${join.team.name} 팀 '
          '${join.memberCount}명이 들어왔어요.',
    ),
  );

  String _time(DateTime time) {
    final local = time.toLocal();
    final period = local.hour < 12 ? '오전' : '오후';
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$period$hour:${local.minute.toString().padLeft(2, '0')}';
  }
}
