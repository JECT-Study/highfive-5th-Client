import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/chat_repository.dart';
import '../../models/chat_inbox_item.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';

/// 로그인 세션 하나에 쓸 실서버 저장소를 만든다 (`app/di.dart`에 등록).
/// 세션에 맞춰 만들고 폐기하는 일은 app이 한다. 테스트는 overrides로 바꿔 끼운다.
final chatRepositoryFactoryProvider = Provider<ChatRepository Function()>(
  (ref) =>
      () => getIt<ChatRepository>(),
);

/// app이 로그인 세션의 실서버 저장소 또는 명시적으로 활성화한 fake를 주입한다.
/// 기본은 fail closed이며 feature가 auth나 앱 설정을 읽지 않는다.
final chatRepositoryProvider = Provider<ChatRepository?>((ref) => null);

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
