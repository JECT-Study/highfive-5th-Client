import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/chat/data/repositories/chat_repository.dart';
import '../features/chat/models/chat_room.dart';
import '../shared/widgets/app_icon.dart';
import '../shared/widgets/app_top_bar.dart';
import 'chat_composition.dart';

/// 공연 ID로 실제 방을 찾은 뒤, 응답이 출발한 공연과 세션에서만 이동한다.
class ConcertChatEntry extends ConsumerStatefulWidget {
  const ConcertChatEntry({
    super.key,
    required this.concertId,
    required this.onOpen,
  });

  final int concertId;
  final ValueChanged<String> onOpen;

  @override
  ConsumerState<ConcertChatEntry> createState() => _ConcertChatEntryState();
}

class _ConcertChatEntryState extends ConsumerState<ConcertChatEntry> {
  var _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    final concertId = widget.concertId;
    final route = ModalRoute.of(context);
    final repository = ref.read(chatRemoteRepositoryProvider);
    if (repository is! ConcertChatLookup) return;
    setState(() => _opening = true);
    bool sameConcertAndSession() =>
        widget.concertId == concertId &&
        route?.isCurrent == true &&
        identical(repository, ref.read(chatRemoteRepositoryProvider));
    try {
      final roomId = await (repository as ConcertChatLookup).findConcertRoom(
        concertId,
      );
      if (mounted && sameConcertAndSession()) widget.onOpen(roomId);
    } catch (error) {
      if (!mounted || !sameConcertAndSession()) return;
      final message = switch (error) {
        ChatException(reason: ChatFailure.roomMissing) =>
          '첫 참여 팀이 합류하면 공연 채팅방이 열려요.',
        ChatException(reason: ChatFailure.forbidden) =>
          '이 공연에 참여한 밴드만 채팅방을 볼 수 있어요.',
        _ => '공연 채팅방을 열지 못했어요. 다시 시도해 주세요.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppIconButton(
    key: const ValueKey('concert_chat_open'),
    icon: const AppIcon(AppIcons.message),
    tooltip: '공연 채팅 열기',
    onPressed: _opening ? null : _open,
  );
}
