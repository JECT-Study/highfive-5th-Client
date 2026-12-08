import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_room_alert_store.dart';
import 'package:highfive/features/chat/presentation/providers/chat_room_alerts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storage = FlutterSecureStorage();
  late ChatRoomAlertStore store;

  ProviderContainer signedInAs(String? account) => ProviderContainer.test(
    overrides: [
      chatAlertAccountIdProvider.overrideWithValue(account),
      chatRoomAlertStoreProvider.overrideWithValue(store),
    ],
  );

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    store = ChatRoomAlertStore(storage, 'dev');
  });

  test('단건과 여러 방을 연이어 바꿔도 각 변경이 유지되고 재시작 시 복원된다', () async {
    final container = signedInAs('1');
    expect(await container.read(chatRoomAlertsProvider.future), isEmpty);
    final alerts = container.read(chatRoomAlertsProvider.notifier);
    await Future.wait([
      alerts.setMuted({'41', '42'}, true),
      alerts.setMuted({'43'}, true),
      alerts.setMuted({'42'}, false),
    ]);
    expect(container.read(chatRoomAlertsProvider).requireValue, {'41', '43'});
    expect(await ChatRoomAlertStore(storage, 'dev').read('1'), {'41', '43'});
  });

  test('다른 계정과 빌드 환경은 설정을 공유하지 않고 탈퇴한 계정의 값만 삭제한다', () async {
    final first = signedInAs('1');
    await first.read(chatRoomAlertsProvider.future);
    await first.read(chatRoomAlertsProvider.notifier).setMuted({'41'}, true);

    final second = signedInAs('2');
    expect(await second.read(chatRoomAlertsProvider.future), isEmpty);
    await second.read(chatRoomAlertsProvider.notifier).setMuted({'42'}, true);
    expect(await ChatRoomAlertStore(storage, 'prod').read('1'), isEmpty);

    await store.clear('1');
    expect(await store.read('1'), isEmpty);
    expect(await store.read('2'), {'42'});
  });

  test('로그인 정보가 없으면 조회와 저장을 거절한다', () async {
    final container = signedInAs(null);
    await expectLater(
      container.read(chatRoomAlertsProvider.future),
      throwsStateError,
    );
    await expectLater(
      container.read(chatRoomAlertsProvider.notifier).setMuted({'41'}, true),
      throwsStateError,
    );
    expect(await storage.readAll(), isEmpty);
  });

  test('이전 계정의 진행 중인 쓰기가 새 계정 설정을 바꾸지 않는다', () async {
    final container = signedInAs('1');
    await container.read(chatRoomAlertsProvider.future);
    final previous = container.read(chatRoomAlertsProvider.notifier);
    await previous.setMuted({'41'}, true);
    final pending = expectLater(
      previous.setMuted({'42'}, true),
      throwsStateError,
    );
    container.updateOverrides([
      chatAlertAccountIdProvider.overrideWithValue('2'),
      chatRoomAlertStoreProvider.overrideWithValue(store),
    ]);
    expect(await container.read(chatRoomAlertsProvider.future), isEmpty);
    await pending;
    expect(await store.read('1'), {'41'});
    expect(await store.read('2'), isEmpty);
    expect(container.read(chatRoomAlertsProvider).requireValue, isEmpty);
  });
}
