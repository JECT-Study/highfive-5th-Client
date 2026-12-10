import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/data/services/my_concerts_service.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/performances/presentation/views/my_concerts_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../../../helpers/concert_http_adapter.dart';

void main() {
  testWidgets('두 소속 팀의 공연은 한 장이고 한국 자정 뒤에도 미정·지난 공연이 서버 목록에 남는다', (
    tester,
  ) async {
    final adapter = ConcertHttpAdapter((request) {
      final content = switch (request.queryParameters['type']) {
        'ONGOING' => [
          {
            'concertId': 41,
            'title': '두 팀이 참여한 공연',
            'performDate': '2026-12-07',
            'place': '마포 라이브홀',
            'region': '서울 마포구',
            'status': 'SELLING',
            'isHost': true,
            'myBands': [
              {'bandId': 1, 'name': '첫 번째 팀'},
              {'bandId': 2, 'name': '두 번째 팀'},
            ],
          },
          {
            'concertId': 42,
            'title': '날짜를 정할 공연',
            'performDate': null,
            'region': '부산 해운대구',
            'status': 'PREPARING',
            'isHost': false,
            'myBands': [
              {'bandId': 1, 'name': '첫 번째 팀'},
            ],
          },
          {
            'concertId': 43,
            'title': '장소를 정할 공연',
            'status': 'PREPARING',
            'isHost': false,
          },
        ],
        'PAST' => [
          {
            'concertId': 40,
            'title': '지난 공연',
            'performDate': '2026-12-06',
            'status': 'ENDED',
            'isHost': false,
            'myBands': [
              {'bandId': 2, 'name': '두 번째 팀'},
            ],
          },
        ],
        _ => throw StateError('예상하지 못한 공연 조회'),
      };
      return concertResponse({'page': 1, 'hasNext': false, 'content': content});
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    final opened = <int>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myConcertsRepositoryProvider.overrideWithValue(
            RemoteMyConcertsRepository(
              MyConcertsService(dio),
              loadRegionNames: () async => fail('서버가 지역 이름을 제공했습니다.'),
            ),
          ),
          // UTC는 아직 6일, 한국은 7일 00:01이다.
          myConcertsClockProvider.overrideWithValue(
            () => DateTime.utc(2026, 12, 6, 15, 1),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MyConcertsSection(
                onOpenConcert: (id) async => opened.add(id),
              ),
            ),
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpAndSettle();

    final sharedConcert = find.byKey(MyConcertsSection.cardKey(41));
    expect(sharedConcert, findsOneWidget);
    final regionOnly = find.byKey(MyConcertsSection.cardKey(42));
    expect(
      find.descendant(of: sharedConcert, matching: find.text('마포 라이브홀')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: regionOnly, matching: find.text('부산 해운대구')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(MyConcertsSection.cardKey(43)),
        matching: find.text('장소가 확정되면 열 수 있어요'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(MyConcertsSection.historyKey(40)), findsOneWidget);
    expect(find.byKey(MyConcertsSection.cardKey(40)), findsNothing);
    await tester.ensureVisible(regionOnly);
    await tester.tap(regionOnly);
    await tester.pumpAndSettle();
    expect(opened, [42]);
  });
}
