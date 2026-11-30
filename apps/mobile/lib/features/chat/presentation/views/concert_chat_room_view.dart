import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/message/chat_top_bar.dart';
import '../../../../shared/widgets/message/message_bubble.dart';
import '../../../../shared/widgets/message/system_message.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../view_models/chat_command_view_model.dart';
import '../widgets/concert_chat_footer.dart';
import '../widgets/concert_chat_participants.dart';
import '../widgets/chat_read_boundary.dart';

/// roomId는 조회 대상일 뿐이며 세션·참가 권한은 저장소에서 다시 검사한다.
/// Layout: 고정 상단 바, 메시지 ListView 하나, SafeArea 안의 역할별 하단.
class ConcertChatRoomView extends ConsumerStatefulWidget {
  const ConcertChatRoomView({
    super.key,
    required this.roomId,
    required this.onBack,
    this.onMembers,
    this.showParticipants = false,
    this.demoControls,
  });

  final String roomId;
  final VoidCallback onBack;
  final VoidCallback? onMembers;
  final bool showParticipants;
  final Widget? demoControls;

  @override
  ConsumerState<ConcertChatRoomView> createState() =>
      _ConcertChatRoomViewState();
}

class _ConcertChatRoomViewState extends ConsumerState<ConcertChatRoomView> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  final _bubbles = <String, GlobalKey>{};

  /// 레이아웃 뒤 목록 영역 안에 전부 보이는 가장 최신 말풍선.
  String? _visibleThrough;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_measureAfterLayout);
  }

  /// 스크롤 직후에는 이전 배치가 남아 있으므로 다음 레이아웃 뒤에 쟰다.
  void _measureAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureVisible();
    });
  }

  @override
  void didUpdateWidget(ConcertChatRoomView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roomId != widget.roomId) {
      _draft.clear();
      _bubbles.clear();
      _visibleThrough = null;
    }
  }

  void _measureVisible() {
    final viewport = _viewport.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return;
    final top = viewport.localToGlobal(Offset.zero).dy;
    final bottom = top + viewport.size.height;
    final messages =
        ref.read(chatRoomProvider(widget.roomId)).value?.messages ?? const [];
    String? newest;
    for (final message in messages.reversed) {
      final box = _bubbles[message.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y >= top - 0.5 && y + box.size.height <= bottom + 0.5) {
        newest = message.id;
        break;
      }
    }
    if (newest != _visibleThrough) setState(() => _visibleThrough = newest);
  }

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(chatRepositoryProvider, (previous, next) {
      if (!identical(previous, next)) _draft.clear();
    });
    ref.listen(chatRoomProvider(widget.roomId), (previous, next) {
      final before = previous?.value?.access;
      final after = next.value?.access;
      if (before != null &&
          after != null &&
          (before.roleRevision != after.roleRevision ||
              (before.canSend && !after.canSend))) {
        _draft.clear();
      }
    });
    final snapshot = ref.watch(chatRoomProvider(widget.roomId));
    final command = ref.watch(chatCommandProvider);
    final repository = ref.watch(chatRepositoryProvider);
    return snapshot.when(
      skipLoadingOnReload: false,
      loading: () => Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: widget.onBack)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: widget.onBack)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('채팅방을 열 수 없어요. 참여 권한을 확인해 주세요.'),
              TextButton(
                key: const ValueKey('concert_chat_retry'),
                onPressed: () =>
                    ref.invalidate(chatRoomProvider(widget.roomId)),
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      ),
      data: (room) {
        if (room.kind != ChatRoomKind.performance || repository == null) {
          return const Scaffold(
            body: Center(child: Text('공연 채팅방에 참여할 수 없어요.')),
          );
        }
        final actor = repository.actor;
        final actorId = actor.id;
        final actorTeamId = actor.teamId;
        if (widget.showParticipants) {
          // Figma 1332:4123: 투명 경로 위에서 방을 dim 처리하고 오른쪽 패널만 그린다.
          return Align(
            alignment: Alignment.centerRight,
            child: ConcertChatParticipants(room: room, onClose: widget.onBack),
          );
        }
        _measureAfterLayout();
        return ChatReadBoundary(
          roomId: room.id,
          // 화면에 전부 보인 가장 최신 말풍선까지만 읽는다.
          enabled: _visibleThrough != null,
          throughMessageId: _visibleThrough,
          child: Scaffold(
            appBar: ChatTopBar(
              type: ChatTopBarType.jointPerformanceChat,
              title: room.target.title,
              subtitles: ['대표자 채팅', '참여 ${room.participants.length}명'],
              backTooltip: '뒤로',
              onBack: widget.onBack,
              moreTooltip: '더보기',
              onMore: null,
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
                  child: KeyedSubtree(
                    key: _viewport,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ListView(
                        key: const ValueKey('concert_chat_messages'),
                        controller: _scroll,
                        reverse: true,
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(AppSpacing.x5),
                        // 오래된 순서로 만든 뒤 reverse 목록에 맞춰 뒤집는다.
                        children: _timeline(
                          room,
                          actorId,
                          actorTeamId,
                        ).reversed.toList(),
                      ),
                    ),
                  ),
                ),
                if (command.hasError)
                  const Padding(
                    key: ValueKey('concert_chat_send_error'),
                    padding: EdgeInsets.all(AppSpacing.x3),
                    child: Text('메시지를 보내지 못했어요. 다시 시도해 주세요.'),
                  ),
                ConcertChatFooter(
                  canSend: room.access.canSend,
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
                                expectedRevision: actor.roleRevision,
                              );
                          if (mounted &&
                              sent &&
                              identical(
                                repository,
                                ref.read(chatRepositoryProvider),
                              ) &&
                              repository.actor.roleRevision ==
                                  actor.roleRevision &&
                              widget.roomId == room.id &&
                              _draft.text == submitted) {
                            _draft.clear();
                          }
                        },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 합류 안내는 저장소가 기록한 대화 위치에 둔다. 첫 합류는 규칙 안내보다 먼저 보인다.
  List<Widget> _timeline(ChatRoom room, String actorId, String actorTeamId) => [
    for (final join in room.joins)
      if (join.afterMessageId == null) _joinNotice(join, first: true),
    const SystemMessage(message: '대표자만 메시지를 보낼 수 있고, 팀원은 읽기만 해요.'),
    for (final message in room.messages) ...[
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.x5),
        child: KeyedSubtree(
          key: _bubbles.putIfAbsent(message.id, GlobalKey.new),
          child: message.kind == ChatMessageKind.handover
              ? SystemMessage(
                  key: ValueKey('concert_message_${message.id}'),
                  message: message.text,
                )
              : MessageBubble(
                  key: ValueKey('concert_message_${message.id}'),
                  direction: message.authorId == actorId
                      ? MessageBubbleDirection.sent
                      : MessageBubbleDirection.received,
                  message: message.text,
                  senderName: message.authorId == actorId
                      ? null
                      : message.authorName,
                  bandLabel: message.teamId == actorTeamId
                      ? null
                      : '${room.teams.firstWhere((team) => team.id == message.teamId).name} 대표',
                  time: _time(message.sentAt),
                ),
        ),
      ),
      for (final join in room.joins)
        if (join.afterMessageId == message.id) _joinNotice(join, first: false),
    ],
  ];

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
