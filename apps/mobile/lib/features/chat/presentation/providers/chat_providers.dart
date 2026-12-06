import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/band_inquiry_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../models/chat_inbox_item.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';

/// app이 로그인 세션의 실서버 저장소 또는 명시적으로 활성화한 fake를 주입한다.
/// 기본은 fail closed이며 feature가 auth나 앱 설정을 읽지 않는다.
final chatRepositoryProvider = Provider<ChatRepository?>((ref) => null);

/// 소속 밴드에는 일반 팀원으로 참여한 팀도 있다. 대표자가 바뀌면 선택지를 다시 읽는다.
final chatLeaderBandIdsProvider = FutureProvider.autoDispose
    .family<Set<String>, int>(
      (ref, roleRevision) async {
        final repository = ref.watch(chatRepositoryProvider);
        if (repository case BandInquiryRepository bands) {
          final memberships = await bands.fetchInquiryBands();
          return {
            for (final band in memberships)
              if (band.isLeader) '${band.bandId}',
          };
        }
        throw const ChatException(ChatFailure.unavailable);
      },
      dependencies: [chatRepositoryProvider],
      retry: (_, _) => null,
    );

final chatRoomsProvider = StreamProvider.autoDispose
    .family<List<ChatRoomSummary>, ChatInboxTab>(
      (ref, tab) {
        final repository = ref.watch(chatRepositoryProvider);
        if (repository == null) {
          throw const ChatException(ChatFailure.unavailable);
        }
        return repository.inbox(tab: tab);
      },
      dependencies: [chatRepositoryProvider],
      retry: (_, _) => null,
    );

final chatRoomProvider = StreamProvider.autoDispose.family<ChatRoom, String>(
  (ref, id) {
    final repository = ref.watch(chatRepositoryProvider);
    if (repository == null) {
      throw const ChatException(ChatFailure.unavailable);
    }
    return repository.watchRoom(id);
  },
  dependencies: [chatRepositoryProvider],
  retry: (_, _) => null,
);
