import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/view_models/inquiry_decision_view_model.dart';

class _HeldDecisionRepository implements ChatRepository {
  _HeldDecisionRepository(this.delegate);
  final ChatRepository delegate;
  final gate = Completer<void>();

  @override
  ChatActor get actor => delegate.actor;
  @override
  Future<ChatRoom> openInquiry(InquiryTarget target) =>
      delegate.openInquiry(target);
  @override
  Stream<List<ChatRoom>> rooms() => delegate.rooms();
  @override
  Stream<ChatRoom> watchRoom(String roomId) => delegate.watchRoom(roomId);
  @override
  Future<void> send(String roomId, String text) => delegate.send(roomId, text);
  @override
  Future<ChatRoom> decideInquiry(
    String roomId,
    InquiryDecision decision,
  ) async {
    await gate.future;
    return delegate.decideInquiry(roomId, decision);
  }

  @override
  Future<ConcertMembershipGrant?> membershipGrant(String roomId) =>
      delegate.membershipGrant(roomId);
  @override
  void dispose() => delegate.dispose();
}

void main() {
  test('기본 연결은 결정과 공연 권한 조회를 차단한다', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final provider = inquiryDecisionProvider('unknown');
    final subscription = container.listen(provider, (previous, next) {});
    addTearDown(subscription.close);
    final vm = container.read(provider.notifier);
    expect(await vm.decide(InquiryDecision.accepted), isNull);
    expect(await vm.membershipGrant(), isNull);
    expect(container.read(provider).hasError, isTrue);
  });

  test('결정 중 재입력을 막고 실패 후 재시도하면 오류를 지운다', () async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    final held = _HeldDecisionRepository(store.bind(ChatDemoFixture.host.id));
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(held)],
    );
    addTearDown(container.dispose);
    final provider = inquiryDecisionProvider(room.id);
    final subscription = container.listen(provider, (previous, next) {});
    addTearDown(subscription.close);
    final vm = container.read(provider.notifier);
    final invalid = vm.decide(InquiryDecision.pending);
    expect(container.read(provider).isLoading, isTrue);
    expect(await vm.decide(InquiryDecision.accepted), isNull);
    held.gate.complete();
    expect(await invalid, isNull);
    expect(container.read(provider).hasError, isTrue);
    final accepted = await vm.decide(InquiryDecision.accepted);
    expect(accepted!.membershipGrant, isNotNull);
    expect(container.read(provider).hasError, isFalse);
    expect(container.read(provider).isLoading, isFalse);
    expect(accepted.messages.length, 1);
  });

  test('이전 세션의 지연된 결정은 새 세션이나 다른 방 상태를 바꾸지 않는다', () async {
    final oldStore = FakeChatStore(actors: ChatDemoFixture.actors);
    final nextStore = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(oldStore.dispose);
    addTearDown(nextStore.dispose);
    final oldApplicant = oldStore.bind(ChatDemoFixture.applicant.id);
    final room = await oldApplicant.openInquiry(ChatDemoFixture.target);
    final held = _HeldDecisionRepository(
      oldStore.bind(ChatDemoFixture.host.id),
    );
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(held)],
    );
    addTearDown(container.dispose);
    final provider = inquiryDecisionProvider(room.id);
    final subscription = container.listen(provider, (previous, next) {});
    final other = container.listen(
      inquiryDecisionProvider('other'),
      (previous, next) {},
    );
    addTearDown(subscription.close);
    addTearDown(other.close);
    final pending = container
        .read(provider.notifier)
        .decide(InquiryDecision.accepted);
    expect(container.read(inquiryDecisionProvider('other')).isLoading, isFalse);
    oldStore.dispose();
    container.updateOverrides([
      chatRepositoryProvider.overrideWithValue(
        nextStore.bind(ChatDemoFixture.host.id),
      ),
    ]);
    await container.pump();
    held.gate.complete();
    expect(await pending, isNull);
    expect(container.read(provider).hasError, isFalse);
    expect(
      await container.read(chatRepositoryProvider)!.rooms().first,
      isEmpty,
    );
  });
}
