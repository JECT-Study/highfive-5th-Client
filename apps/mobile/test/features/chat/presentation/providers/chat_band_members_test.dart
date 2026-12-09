import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';

class _Repository extends Fake implements ChatRepository {}

void main() {
  test('계정이 바뀌면 이전 세션에서 기다리던 팀원 명단을 버린다', () async {
    final oldRequest = Completer<List<ChatActor>>();
    final firstSession = _Repository();
    final secondSession = _Repository();
    const newMember = ChatActor(
      id: '4',
      teamId: '2',
      name: '새 대표자',
      role: ChatRole.leader,
    );
    const previousMember = ChatActor(
      id: '3',
      teamId: '2',
      name: '이전 팀원',
      role: ChatRole.member,
    );
    final container = ProviderContainer.test(
      overrides: [
        chatRepositoryProvider.overrideWithValue(firstSession),
        chatBandMembersLoaderProvider.overrideWithValue(
          (_) => oldRequest.future,
        ),
      ],
    );
    final provider = chatBandMembersProvider('2');
    final values = <List<ChatActor>>[];
    container.listen(provider, (_, value) {
      if (value.asData case final data?) values.add(data.value);
    }, fireImmediately: true);
    expect(container.read(provider).isLoading, isTrue);
    container.updateOverrides([
      chatRepositoryProvider.overrideWithValue(secondSession),
      chatBandMembersLoaderProvider.overrideWithValue((_) async => [newMember]),
    ]);
    expect(await container.read(provider.future), [newMember]);
    oldRequest.complete([previousMember]);
    await container.pump();

    expect(container.read(provider).requireValue, [newMember]);
    expect(
      values.expand((members) => members),
      isNot(contains(previousMember)),
    );
  });
}
