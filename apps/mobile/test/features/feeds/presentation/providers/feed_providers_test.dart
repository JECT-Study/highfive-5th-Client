import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';

import '../../../../helpers/concert_member_fixture.dart';

void main() {
  late PendingConcertRepository concerts;
  late PendingParticipantsRepository participants;
  late ProviderContainer container;

  setUp(() {
    concerts = PendingConcertRepository();
    participants = PendingParticipantsRepository();
    container = ProviderContainer(
      overrides: [
        feedConcertRepositoryProvider.overrideWithValue(concerts),
        feedParticipantsRepositoryProvider.overrideWithValue(participants),
      ],
    );
    addTearDown(container.dispose);
    container.listen(feedWriterProvider(7), (_, _) {});
  });

  test('명단 요청을 상세 응답 전에 함께 시작한다', () {
    expect(concerts.calls, 1);
    expect(participants.calls, 1);
  });

  for (final rosterFirst in [true, false]) {
    test('${rosterFirst ? '명단이 먼저' : '상세가 먼저'} 도착해도 내 밴드 이름이 맞다', () async {
      final result = container.read(feedWriterProvider(7).future);
      if (rosterFirst) {
        participants.completer.complete(memberFixtureRoster());
        concerts.completer.complete(memberFixtureDetail());
      } else {
        concerts.completer.complete(memberFixtureDetail());
        participants.completer.complete(memberFixtureRoster());
      }
      final value = await result;
      expect(value.bands.map((band) => band.bandId), [3]);
      expect(value.bands.map((band) => band.name), ['밴드 셋']);
      expect(value.isHostLeader, isTrue);
    });
  }

  test('명단이 실패하면 기본 이름을 쓴다', () async {
    final result = container.read(feedWriterProvider(7).future);
    participants.completer.completeError(StateError('roster'));
    concerts.completer.complete(memberFixtureDetail());
    final value = await result;
    expect(value.bands.map((band) => band.name), ['내 밴드']);
  });

  test('상세가 먼저 실패해도 오류는 그대로이고 늦은 명단 실패는 처리된다', () async {
    final failure = expectLater(
      container.read(feedWriterProvider(7).future),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
    );
    concerts.completer.completeError(const ApiException(statusCode: 404));
    await failure;
    participants.completer.completeError(StateError('late roster'));
    await Future<void>.value();
  });
}
