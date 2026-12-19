import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/models/next_step.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/auth/presentation/providers/session_providers.dart';
import '../features/bands/presentation/providers/band_profile_providers.dart';
import '../features/chat/data/repositories/chat_demo_fixture.dart';
import '../features/chat/data/repositories/chat_repository.dart';
import '../features/chat/data/repositories/fake_chat_store.dart';
import '../features/chat/models/chat_room.dart';
import '../features/chat/presentation/providers/chat_providers.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/widgets/app_icon.dart';
import 'providers.dart';

/// 로그아웃 명령 시작부터 차단한다. 새 로그인 세션에서만 다시 활성화된다.
final chatSessionGateProvider = NotifierProvider<ChatSessionGate, bool>(
  ChatSessionGate.new,
);

class ChatSessionGate extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(sessionProvider);
    final subscription = ref
        .watch(sessionExpiryProvider)
        .stream
        .listen((_) => close());
    ref.onDispose(subscription.cancel);
    return true;
  }

  void close() => state = false;
}

/// 인증을 마친(약관 동의 뒤) 세션이 열려 있다. 채팅 저장소는 이 동안만 있다.
bool _chatSessionOpen(Ref ref) {
  final session = ref.watch(sessionProvider);
  return ref.watch(chatSessionGateProvider) &&
      !session.isLoading &&
      !session.hasError &&
      session.value != null &&
      session.value!.nextStep != NextStep.terms;
}

bool _chatFakeSelected(Ref ref) {
  final env = ref.watch(appEnvProvider);
  return env.isDev && env.chatFakeEnabled;
}

/// 기본 연결: 로그인 세션마다 실서버 저장소를 하나 만든다.
/// 로그아웃·계정 전환·세션 만료에서 캐시와 소켓을 함께 폐기한다.
final chatRemoteRepositoryProvider = Provider<ChatRepository?>((ref) {
  if (_chatFakeSelected(ref) || !_chatSessionOpen(ref)) return null;
  final repository = ref.watch(chatRepositoryFactoryProvider)();
  // ref의 재빌드를 기다리지 않고 이전 세션의 핸들을 즉시 폐기한다.
  ref.listen(sessionProvider, (_, _) => repository.dispose());
  ref.listen(chatSessionGateProvider, (_, _) => repository.dispose());
  ref.onDispose(repository.dispose);
  return repository;
});

/// 푸시 위젯의 하위 scope가 아닌 앱 세션에서 열린 저장소를 확인한다.
/// 채팅을 열기 전에는 알림만으로 저장소를 만들지 않는다.
final refreshOpenChatsProvider = Provider<void Function({int? roomId})>((ref) {
  return ({int? roomId}) {
    if (!ref.exists(chatRemoteRepositoryProvider)) return;
    if (ref.read(chatRemoteRepositoryProvider) case ChatActivityRefresh chat) {
      chat.refreshOpenChats(roomId: roomId);
    }
  };
});

final chatFakeStoreProvider = Provider<FakeChatStore?>((ref) {
  if (!_chatFakeSelected(ref) || !_chatSessionOpen(ref)) return null;
  final store = FakeChatStore(
    actors: [...ChatDemoFixture.actors, ChatDemoFixture.hostMember],
    posts: const [ChatDemoFixture.target],
  );
  // ref의 재빌드/autoDispose를 기다리지 않고 이전 핸들을 즉시 폐기한다.
  ref.listen(sessionProvider, (_, _) => store.dispose());
  ref.listen(chatSessionGateProvider, (_, _) => store.dispose());
  ref.onDispose(store.dispose);
  return store;
});

final chatDemoActorProvider = NotifierProvider<ChatDemoActor, String>(
  ChatDemoActor.new,
);

class ChatDemoActor extends Notifier<String> {
  @override
  String build() {
    ref.watch(sessionProvider);
    return ChatDemoFixture.applicant.id;
  }

  void select(String actorId) => state = actorId;
}

/// 명시적으로 활성화한 dev fake의 현재 actor 핸들.
final chatDemoRepositoryProvider = Provider<FakeChatRepository?>((ref) {
  final store = ref.watch(chatFakeStoreProvider);
  final actorId = ref.watch(chatDemoActorProvider);
  if (store == null) return null;
  final repository = store.bind(actorId);
  ref.listen(chatDemoActorProvider, (_, _) => repository.dispose());
  ref.onDispose(repository.dispose);
  return repository;
});

/// 채팅 화면에 주입하는 저장소. 기본은 실서버, dev fake를 켠 빌드만 fake다.
final appChatRepositoryProvider = Provider<ChatRepository?>(
  (ref) =>
      ref.watch(chatDemoRepositoryProvider) ??
      ref.watch(chatRemoteRepositoryProvider),
);

final chatDemoRoomsProvider = StreamProvider<List<ChatRoom>>((ref) {
  return ref.watch(chatDemoRepositoryProvider)?.rooms() ?? const Stream.empty();
});

final chatDemoHandoverProvider =
    NotifierProvider<ChatDemoHandover, AsyncValue<void>>(ChatDemoHandover.new);

class ChatDemoHandover extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() {
    ref.watch(chatFakeStoreProvider);
    return const AsyncData(null);
  }

  void apply(
    FakeChatStore expectedStore,
    String previousLeaderId,
    String nextLeaderId, {
    required int expectedRevision,
  }) {
    if (state.isLoading) return;
    final store = ref.read(chatFakeStoreProvider);
    state = const AsyncLoading();
    try {
      if (store == null) throw const ChatException(ChatFailure.unavailable);
      if (!identical(store, expectedStore)) {
        throw const ChatException(ChatFailure.sessionEnded);
      }
      store.applyLeaderHandover(
        previousLeaderId: previousLeaderId,
        nextLeaderId: nextLeaderId,
        expectedRevision: expectedRevision,
      );
      state = const AsyncData(null);
    } on ChatException catch (error, stack) {
      state = AsyncError(error, stack);
    }
  }
}

/// 인증은 기존 router redirect를 따른다. fake actor는 auth와 독립적이다.
/// fake가 아니면 데모 컨트롤·데모 공고 없이 실서버 저장소만 주입한다.
class ChatComposition extends ConsumerWidget {
  const ChatComposition({super.key, required this.builder});
  final Widget Function(BuildContext, Widget?, InquiryTarget?) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(appChatRepositoryProvider);
    final demo = ref.watch(chatDemoRepositoryProvider);
    ref.watch(chatDemoRoomsProvider);
    final handover = ref.watch(chatDemoHandoverProvider);
    final store = ref.watch(chatFakeStoreProvider);
    final actors = store?.actors ?? const <ChatActor>[];
    final current = demo?.actor;
    final controls = demo == null || store == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('FAKE · 이 로그인 세션에서만 보관')),
                    DropdownButton<String>(
                      key: const ValueKey('chat_demo_actor'),
                      icon: const AppIcon(AppIcons.chevronDown),
                      value: demo.actor.id,
                      items: [
                        for (final actor in actors)
                          DropdownMenuItem(
                            value: actor.id,
                            child: Text(actor.name),
                          ),
                      ],
                      onChanged: (id) {
                        if (id != null) {
                          ref.read(chatDemoActorProvider.notifier).select(id);
                        }
                      },
                    ),
                  ],
                ),
                if (current != null && current.role == ChatRole.leader)
                  for (final successor in actors)
                    if (successor.teamId == current.teamId &&
                        successor.role == ChatRole.member)
                      TextButton(
                        key: ValueKey('chat_fake_handover_${successor.id}'),
                        onPressed: handover.isLoading
                            ? null
                            : () => ref
                                  .read(chatDemoHandoverProvider.notifier)
                                  .apply(
                                    store,
                                    current.id,
                                    successor.id,
                                    expectedRevision: current.roleRevision,
                                  ),
                        child: Text('FAKE 대표자 변경 이벤트: ${successor.name}에게 위임'),
                      ),
                if (handover.hasError)
                  const Text('FAKE 위임을 적용하지 못했어요. 현재 대표자를 확인해 주세요.'),
              ],
            ),
          );
    return ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        chatBandMembersLoaderProvider.overrideWith((ref) {
          if (demo != null || repository == null) return null;
          ref.watch(bandMembersRevisionProvider);
          final profiles = ref.watch(bandProfileRepositoryProvider);
          return (bandId) async {
            final profile = await profiles.fetchProfile(bandId);
            if (profile == null || profile.bandId != bandId) {
              throw const ChatException(ChatFailure.bandMissing);
            }
            return [
              for (final member in profile.members)
                ChatActor(
                  id: member.userId.toString(),
                  teamId: bandId.toString(),
                  name: member.nickname,
                  role: member.isLeader ? ChatRole.leader : ChatRole.member,
                ),
            ];
          };
        }),
      ],
      child: Builder(
        builder: (context) => builder(
          context,
          controls,
          current?.teamId == ChatDemoFixture.applicant.teamId &&
                  current?.role == ChatRole.leader
              ? ChatDemoFixture.target
              : null,
        ),
      ),
    );
  }
}
