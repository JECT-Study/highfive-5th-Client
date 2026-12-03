import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/view_models/chat_inbox_view_model.dart';

const _host = ChatActor(
  id: 'host',
  teamId: 'host-team',
  name: '주최 대표',
  role: ChatRole.leader,
);
const _applicant = ChatActor(
  id: 'applicant',
  teamId: 'applicant-team',
  name: '문의 대표',
  role: ChatRole.leader,
);
const _outsider = ChatActor(
  id: 'outsider',
  teamId: 'unrelated-team',
  name: '외부 사용자',
  role: ChatRole.member,
);
const _member = ChatActor(
  id: 'member',
  teamId: 'applicant-team',
  name: '문의팀 멤버',
  role: ChatRole.member,
);
const _target = InquiryTarget(
  postId: 'post',
  concertId: 'concert',
  title: '합동공연',
  details: [],
  host: InquiryTeam(id: 'host-team', name: '주최팀'),
  applicant: InquiryTeam(id: 'applicant-team', name: '문의팀'),
);

FakeChatStore _store() => FakeChatStore(
  actors: [_host, _applicant, _outsider, _member],
  clock: () => DateTime.utc(2026, 11, 28, 15),
);

Future<void> _settle(ProviderContainer container) async {
  await container.read(chatRoomsProvider(ChatInboxTab.all).future);
  await container.pump();
}

void main() {
  test('각 팀은 상대 이름과 자기 방향을 보고 외부 사용자는 방을 보지 못한다', () async {
    final store = _store();
    addTearDown(store.dispose);
    await store.bind(_applicant.id).openInquiry(_target);

    for (final (actor, tab, name) in [
      (_host, ChatInboxTab.received, '문의팀'),
      (_applicant, ChatInboxTab.sent, '주최팀'),
      (_member, ChatInboxTab.sent, '주최팀'),
    ]) {
      final repository = store.bind(actor.id);
      final container = ProviderContainer.test(
        overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      );
      container.listen(chatInboxProvider(ChatInboxTab.all), (_, _) {});
      await _settle(container);
      final item = container
          .read(chatInboxProvider(ChatInboxTab.all))
          .requireValue
          .single;
      expect((item.tab, item.name), (tab, name));
    }

    final container = ProviderContainer.test(
      overrides: [
        chatRepositoryProvider.overrideWithValue(store.bind(_outsider.id)),
      ],
    );
    container.listen(chatInboxProvider(ChatInboxTab.all), (_, _) {});
    await _settle(container);
    expect(
      container.read(chatInboxProvider(ChatInboxTab.all)).requireValue,
      isEmpty,
    );
  });

  test('내 메시지를 제외하고 다른 방은 읽지 않으며 재진입에도 읽음이 남는다', () async {
    final store = _store();
    addTearDown(store.dispose);
    final applicant = store.bind(_applicant.id);
    final host = store.bind(_host.id);
    final room = await applicant.openInquiry(_target);
    final second = await applicant.openInquiry(
      InquiryTarget(
        postId: 'second-post',
        concertId: 'second-concert',
        title: '다른 공연',
        details: [],
        host: _target.host,
        applicant: _target.applicant,
      ),
    );
    await host.send(room.id, '첫 수신');
    await applicant.send(room.id, '내 발신');
    await host.send(second.id, '다른 방 수신');
    final container = ProviderContainer.test(
      overrides: [chatRepositoryProvider.overrideWithValue(applicant)],
    );
    final subscription = container.listen(
      chatInboxProvider(ChatInboxTab.all),
      (_, _) {},
    );
    await _settle(container);
    expect(
      container
          .read(chatInboxProvider(ChatInboxTab.all))
          .requireValue
          .map((item) => item.unreadCount),
      [1, 1],
    );

    final visible = await applicant.watchRoom(room.id).first;
    container.read(chatReadViewModelProvider).markVisible(visible);
    await container.pump();
    final counts = {
      for (final item
          in container.read(chatInboxProvider(ChatInboxTab.all)).requireValue)
        item.roomId: item.unreadCount,
    };
    expect(counts, {room.id: 0, second.id: 1});

    subscription.close();
    await container.pump();
    container.listen(chatInboxProvider(ChatInboxTab.all), (_, _) {});
    await _settle(container);
    expect(
      container
          .read(chatInboxProvider(ChatInboxTab.all))
          .requireValue
          .firstWhere((item) => item.roomId == room.id)
          .unreadCount,
      0,
    );
  });

  test('계정 핸들 교체 뒤 늦은 이전 방 읽음과 스트림은 새 계정에 섞이지 않는다', () async {
    final oldStore = _store();
    final newStore = _store();
    addTearDown(oldStore.dispose);
    addTearDown(newStore.dispose);
    final oldRepository = oldStore.bind(_applicant.id);
    final newRepository = newStore.bind(_applicant.id);
    final oldRoom = await oldRepository.openInquiry(_target);
    final newRoom = await newRepository.openInquiry(_target);
    await oldStore.bind(_host.id).send(oldRoom.id, '이전 세션');
    await newStore.bind(_host.id).send(newRoom.id, '새 세션');
    final container = ProviderContainer.test(
      overrides: [chatRepositoryProvider.overrideWithValue(oldRepository)],
    );
    container.listen(chatInboxProvider(ChatInboxTab.all), (_, _) {});
    container.listen(chatReadViewModelProvider, (_, _) {});
    await _settle(container);
    final oldSnapshot = await oldRepository.watchRoom(oldRoom.id).first;
    final oldViewModel = container.read(chatReadViewModelProvider);
    oldViewModel.markVisible(oldSnapshot);
    await container.pump();

    container.updateOverrides([
      chatRepositoryProvider.overrideWithValue(newRepository),
    ]);
    await _settle(container);
    await oldStore.bind(_host.id).send(oldRoom.id, '늦은 이전 응답');
    oldViewModel.markVisible(await oldRepository.watchRoom(oldRoom.id).first);
    await container.pump();

    final item = container
        .read(chatInboxProvider(ChatInboxTab.all))
        .requireValue
        .single;
    expect((item.message, item.unreadCount), ('새 세션', 1));
    expect((await oldRepository.watchRoom(oldRoom.id).first).unreadCount, 1);
  });

  test('A에서 읽고 B로 바꿨다가 A로 돌아와도 A의 읽음 위치를 보존한다', () async {
    final store = _store();
    addTearDown(store.dispose);
    final applicant = store.bind(_applicant.id);
    final host = store.bind(_host.id);
    final room = await applicant.openInquiry(_target);
    await host.send(room.id, '수신');
    await applicant.send(room.id, '발신');
    final container = ProviderContainer.test(
      overrides: [chatRepositoryProvider.overrideWithValue(applicant)],
    );
    container.listen(chatInboxProvider(ChatInboxTab.all), (_, _) {});
    await _settle(container);
    container
        .read(chatReadViewModelProvider)
        .markVisible(await applicant.watchRoom(room.id).first);
    await container.pump();

    container.updateOverrides([chatRepositoryProvider.overrideWithValue(host)]);
    await _settle(container);
    expect(
      container
          .read(chatInboxProvider(ChatInboxTab.all))
          .requireValue
          .single
          .unreadCount,
      1,
    );

    container.updateOverrides([
      chatRepositoryProvider.overrideWithValue(store.bind(_applicant.id)),
    ]);
    await _settle(container);
    expect(
      container
          .read(chatInboxProvider(ChatInboxTab.all))
          .requireValue
          .single
          .unreadCount,
      0,
    );
  });

  test('미연결은 빈 목록으로 표시하지 않고 오류 상태를 유지한다', () {
    final container = ProviderContainer.test();
    final state = container.read(chatInboxProvider(ChatInboxTab.all));
    expect(state.hasError, isTrue);
    expect(state.error, isA<ChatException>());
  });

  test('scope 갱신 전 세션이 폐기되어도 늦은 표시 명령은 조용히 버린다', () async {
    final store = _store();
    final repository = store.bind(_applicant.id);
    final room = await repository.openInquiry(_target);
    await store.bind(_host.id).send(room.id, '수신');
    final snapshot = await repository.watchRoom(room.id).first;
    final container = ProviderContainer.test(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(chatReadViewModelProvider, (_, _) {});
    final model = container.read(chatReadViewModelProvider);
    store.dispose();

    expect(() => model.markVisible(snapshot), returnsNormally);
  });
}
