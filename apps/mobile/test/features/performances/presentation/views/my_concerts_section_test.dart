import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/performances/presentation/views/my_concerts_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/widgets/app_band_card.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';
import 'package:highfive/shared/widgets/app_tag.dart';

const _ongoing = MyConcertType.ongoing;
const _past = MyConcertType.past;

typedef _Request = (MyConcertType, int);

class _FakeMyConcertsRepository implements MyConcertsRepository {
  _FakeMyConcertsRepository(
    List<MyConcert> ongoing, {
    List<MyConcert> past = const [],
  }) : pages = {
         (_ongoing, 1): (items: ongoing, hasNext: false),
         (_past, 1): (items: past, hasNext: false),
       };

  final Map<_Request, MyConcertPage> pages;
  final pending = <_Request, Completer<MyConcertPage>>{};
  final failures = <_Request>{};
  final requests = <_Request>[];

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    final request = (type, page);
    requests.add(request);
    if (failures.contains(request)) {
      throw const ApiException(statusCode: 503, code: 'SERVER_001');
    }
    if (pending[request] case final response?) return response.future;
    return pages[request]!;
  }
}

MyConcert _concert(
  int id,
  String? performDate, {
  ConcertStatus status = ConcertStatus.recruiting,
  bool isHost = false,
  String? startTime,
  String title = '공연',
}) => MyConcert(
  concertId: id,
  title: '$title $id',
  status: status,
  performDate: performDate,
  startTime: startTime,
  area: '서울 마포구',
  isHost: isHost,
  posterImageUrl: null,
);

Future<void> _pump(
  WidgetTester tester,
  _FakeMyConcertsRepository repository, {
  Future<void> Function(int concertId)? onOpenConcert,
  Future<void> Function()? onAddConcert,
  DateTime Function()? clock,
  double textScale = 1,
}) {
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        myConcertsRepositoryProvider.overrideWithValue(repository),
        myConcertsClockProvider.overrideWithValue(
          clock ?? () => DateTime.utc(2026, 11, 28, 3),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
            child: MyConcertsSection(
              onOpenConcert: onOpenConcert ?? (_) async {},
              onAddConcert: onAddConcert,
            ),
          ),
        ),
      ),
    ),
  );
}

AppBandCard _card(WidgetTester tester, int concertId) =>
    tester.widget<AppBandCard>(
      find.descendant(
        of: find.byKey(MyConcertsSection.cardKey(concertId)),
        matching: find.byType(AppBandCard),
      ),
    );

List<AppTagStyle> _tagStyles(AppBandCard card) => [
  for (final tag in card.tags) tag.style,
];

void main() {
  testWidgets('목록을 받는 동안 로딩을 보이고, 받으면 내용을 보인다', (tester) async {
    final response = Completer<MyConcertPage>();
    final repository = _FakeMyConcertsRepository(const [])
      ..pending[(_ongoing, 1)] = response;
    await _pump(tester, repository);

    expect(find.byKey(MyConcertsSection.loadingKey), findsOneWidget);
    expect(repository.requests, unorderedEquals([(_ongoing, 1), (_past, 1)]));
    final boxes = find.descendant(
      of: find.byKey(MyConcertsSection.loadingKey),
      matching: find.byType(AppSkeletonBox),
    );
    // 포스터 자리만 폭을 가진다. 글 줄은 비율로 폭이 정해진다.
    expect(
      find.descendant(
        of: find.byKey(MyConcertsSection.loadingKey),
        matching: find.byWidgetPredicate(
          (widget) => widget is AppSkeletonBox && widget.width != null,
        ),
      ),
      findsNWidgets(2),
    );
    final skeletonOrigin = tester.getTopLeft(boxes.first);

    response.complete((items: [_concert(1, '2026-12-20')], hasNext: false));
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.loadingKey), findsNothing);
    expect(find.byKey(MyConcertsSection.cardKey(1)), findsOneWidget);
    // 읽는 동안 덧붙은 세로 여백이 없고 첫 카드가 스켈레톤 자리에서 시작한다.
    expect(
      tester.getTopLeft(find.byKey(MyConcertsSection.cardKey(1))),
      skeletonOrigin,
    );
  });

  testWidgets('진행 중 공연은 카드로, 지난 공연은 이력 줄로 나눠 보인다', (tester) async {
    // UTC는 아직 11월 28일, 한국은 이미 11월 29일이다. 서버 분류를 그대로 표시한다.
    await _pump(
      tester,
      _FakeMyConcertsRepository(
        [_concert(1, '2026-12-20'), _concert(2, null)],
        past: [_concert(3, '2026-11-28')],
      ),
      clock: () => DateTime.utc(2026, 11, 28, 15),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.cardKey(1)), findsOneWidget);
    expect(find.byKey(MyConcertsSection.cardKey(2)), findsOneWidget);
    expect(find.byKey(MyConcertsSection.historyKey(3)), findsOneWidget);
    expect(find.byKey(MyConcertsSection.cardKey(3)), findsNothing);
    expect(find.byType(AppBandEmptyCard), findsNothing);
    expect(find.byKey(MyConcertsSection.emptyHistoryKey), findsNothing);
  });

  testWidgets('공연이 하나도 없으면 내 공연·공연 이력 모두 빈 안내를 보인다', (tester) async {
    await _pump(tester, _FakeMyConcertsRepository(const []));
    await tester.pumpAndSettle();

    expect(find.byType(AppBandCard), findsNothing);
    expect(find.byType(AppBandEmptyCard), findsOneWidget);
    expect(find.byKey(MyConcertsSection.emptyHistoryKey), findsOneWidget);
    // 공연 만들기 화면이 연결되지 않으면 추가 버튼은 비활성이다.
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
  });

  testWidgets('현재 페이지가 모두 숨겨졌으면 마지막 페이지까지 빈 안내를 보류한다', (tester) async {
    final repository = _FakeMyConcertsRepository(const [])
      ..pages[(_ongoing, 1)] = (items: [], hasNext: true)
      ..pages[(_ongoing, 2)] = (items: [], hasNext: false);
    await _pump(tester, repository);
    await tester.pumpAndSettle();
    expect(find.byType(AppBandEmptyCard), findsNothing);

    final more = find.byKey(MyConcertsSection.moreKey(_ongoing));
    await tester.tap(more);
    await tester.pumpAndSettle();

    expect(find.byType(AppBandEmptyCard), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('지난 공연만 있으면 내 공연에는 빈 안내, 공연 이력에는 줄을 보인다', (tester) async {
    await _pump(
      tester,
      _FakeMyConcertsRepository(const [], past: [_concert(3, '2026-10-02')]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppBandEmptyCard), findsOneWidget);
    expect(find.byKey(MyConcertsSection.historyKey(3)), findsOneWidget);
  });

  testWidgets('카드 태그는 공연 상태·주최 여부·남은 날로 정한다', (tester) async {
    await _pump(
      tester,
      _FakeMyConcertsRepository([
        _concert(1, '2026-12-20', status: ConcertStatus.selling, isHost: true),
        _concert(2, null),
        _concert(3, '2026-11-28', status: ConcertStatus.saleClosed),
      ]),
    );
    await tester.pumpAndSettle();

    // 판매 중(Fill) · 주최 · D-day
    expect(_tagStyles(_card(tester, 1)), [
      AppTagStyle.filled,
      AppTagStyle.neutral,
      AppTagStyle.neutral,
    ]);
    expect(_card(tester, 1).tags.last.label, contains('22'));
    // 티켓 전(Outline). 날짜 미정이라 D-day 없음
    expect(_tagStyles(_card(tester, 2)), [AppTagStyle.outlined]);
    // 판매 마감은 시안에 상태 태그가 없고, 공연 당일은 D-day를 보이지 않는다.
    expect(_tagStyles(_card(tester, 3)), isEmpty);
  });

  testWidgets('카드는 월.일(요일)과 시:분, 이력 줄은 연.월.일로 날짜를 보인다', (tester) async {
    await _pump(
      tester,
      _FakeMyConcertsRepository(
        [_concert(1, '2026-12-20', startTime: '19:00:00')],
        past: [_concert(3, '2026-10-02')],
      ),
    );
    await tester.pumpAndSettle();

    expect(_card(tester, 1).date, '12.20(일)');
    expect(_card(tester, 1).time, '19:00');
    expect(
      find.descendant(
        of: find.byKey(MyConcertsSection.historyKey(3)),
        matching: find.text('2026.10.02'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('카드를 누르면 그 공연 ID로 공연 페이지를 열고, 돌아오면 목록을 다시 읽는다', (tester) async {
    final repository = _FakeMyConcertsRepository([
      _concert(1, '2026-12-20'),
      _concert(2, '2027-01-15'),
    ]);
    final opened = <int>[];
    final closed = Completer<void>();
    await _pump(
      tester,
      repository,
      onOpenConcert: (concertId) {
        opened.add(concertId);
        return closed.future;
      },
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(MyConcertsSection.cardKey(2)));
    await tester.pump();

    expect(opened, [2]);
    expect(repository.requests, unorderedEquals([(_ongoing, 1), (_past, 1)]));

    final previous = tester.element(find.byKey(MyConcertsSection.cardKey(2)));
    final reply = repository.pending[(_ongoing, 1)] =
        Completer<MyConcertPage>();
    closed.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(MyConcertsSection.loadingKey), findsNothing);
    expect(
      tester.element(find.byKey(MyConcertsSection.cardKey(2))),
      same(previous),
    );
    reply.complete(repository.pages[(_ongoing, 1)]!);
    await tester.pumpAndSettle();

    expect(
      repository.requests,
      unorderedEquals([(_ongoing, 1), (_past, 1), (_ongoing, 1), (_past, 1)]),
    );
    expect(find.byKey(MyConcertsSection.cardKey(2)), findsOneWidget);
  });

  testWidgets('지난 공연 줄을 눌러도 그 공연 페이지를 연다', (tester) async {
    final opened = <int>[];
    await _pump(
      tester,
      _FakeMyConcertsRepository(const [], past: [_concert(3, '2026-10-02')]),
      onOpenConcert: (concertId) async => opened.add(concertId),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(MyConcertsSection.historyKey(3)));
    await tester.pumpAndSettle();

    expect(opened, [3]);
  });

  testWidgets('진행 중 목록이 실패해도 이력은 표시하고 다시 시도는 진행 중 목록만 읽는다', (tester) async {
    final repository = _FakeMyConcertsRepository(
      [_concert(1, '2026-12-20')],
      past: [_concert(2, '2026-09-10')],
    )..failures.add((_ongoing, 1));
    await _pump(tester, repository);
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.failureKey), findsOneWidget);
    expect(find.byType(AppBandEmptyCard), findsNothing);

    expect(find.byKey(MyConcertsSection.historyKey(2)), findsOneWidget);
    repository.failures.remove((_ongoing, 1));
    await tester.tap(
      find.descendant(
        of: find.byKey(MyConcertsSection.failureKey),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.failureKey), findsNothing);
    expect(find.byKey(MyConcertsSection.cardKey(1)), findsOneWidget);
    expect(
      repository.requests,
      unorderedEquals([(_ongoing, 1), (_past, 1), (_ongoing, 1)]),
    );
  });

  testWidgets('각 목록은 hasNext가 있는 동안에만 더 보이고 다음 페이지 재시도는 카드를 유지한다', (
    tester,
  ) async {
    final repository = _FakeMyConcertsRepository(const [])
      ..pages[(_ongoing, 1)] = (
        items: [_concert(1, '2026-12-20')],
        hasNext: true,
      )
      ..pages[(_ongoing, 2)] = (items: [_concert(2, null)], hasNext: false)
      ..pages[(_past, 1)] = (items: [_concert(3, '2026-11-20')], hasNext: true)
      ..pages[(_past, 2)] = (items: [_concert(4, '2026-11-10')], hasNext: false)
      ..failures.add((_ongoing, 2));
    await _pump(tester, repository);
    await tester.pumpAndSettle();

    final moreOngoing = find.byKey(MyConcertsSection.moreKey(_ongoing));
    final morePast = find.byKey(MyConcertsSection.moreKey(_past));
    await tester.ensureVisible(moreOngoing);
    await tester.tap(moreOngoing);
    await tester.pumpAndSettle();
    expect(find.byKey(MyConcertsSection.cardKey(1)), findsOneWidget);
    expect(morePast, findsOneWidget);

    await tester.ensureVisible(morePast);
    await tester.tap(morePast);
    await tester.pumpAndSettle();
    expect(find.byKey(MyConcertsSection.historyKey(4)), findsOneWidget);
    expect(morePast, findsNothing);
    expect(moreOngoing, findsOneWidget);

    repository.failures.remove((_ongoing, 2));
    await tester.ensureVisible(moreOngoing);
    await tester.tap(moreOngoing);
    await tester.pumpAndSettle();
    expect(find.byKey(MyConcertsSection.cardKey(2)), findsOneWidget);
    expect(moreOngoing, findsNothing);
    expect(repository.requests.where((r) => r.$2 == 2), [
      (_ongoing, 2),
      (_past, 2),
      (_ongoing, 2),
    ]);
  });

  testWidgets('공연 만들기에서 돌아오면 새 공연을 다시 읽어 표시한다', (tester) async {
    final repository = _FakeMyConcertsRepository([]);
    final closed = Completer<void>();
    await _pump(tester, repository, onAddConcert: () => closed.future);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppButton));
    await tester.pump();
    expect(repository.requests, unorderedEquals([(_ongoing, 1), (_past, 1)]));

    repository.pages[(_ongoing, 1)] = (
      items: [_concert(4, '2027-01-10')],
      hasNext: false,
    );
    closed.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.cardKey(4)), findsOneWidget);
  });

  testWidgets('한국 자정에 두 목록을 다시 읽어 서버에서 옮긴 공연을 이력에 보인다', (tester) async {
    var now = DateTime.utc(2026, 11, 28, 14, 59, 59);
    final concert = _concert(1, '2026-11-28');
    final repository = _FakeMyConcertsRepository([concert]);
    await _pump(tester, repository, clock: () => now);
    await tester.pumpAndSettle();
    expect(find.byKey(MyConcertsSection.cardKey(1)), findsOneWidget);

    repository.pages[(_ongoing, 1)] = (items: [], hasNext: false);
    repository.pages[(_past, 1)] = (items: [concert], hasNext: false);
    now = DateTime.utc(2026, 11, 28, 15);
    // 시간 경계 자체가 검증 대상이다. 실제 대기 없이 가상 시계의 자정 타이머를 실행한다.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.cardKey(1)), findsNothing);
    expect(find.byKey(MyConcertsSection.historyKey(1)), findsOneWidget);
  });

  testWidgets('다음 날 앱으로 돌아오면 공연 분류를 갱신한다', (tester) async {
    var now = DateTime.utc(2026, 11, 28, 3);
    final concert = _concert(1, '2026-11-28');
    final repository = _FakeMyConcertsRepository([concert]);
    await _pump(tester, repository, clock: () => now);
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    repository.pages[(_ongoing, 1)] = (items: [], hasNext: false);
    repository.pages[(_past, 1)] = (items: [concert], hasNext: false);
    now = DateTime.utc(2026, 11, 29, 3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(MyConcertsSection.cardKey(1)), findsNothing);
    expect(find.byKey(MyConcertsSection.historyKey(1)), findsOneWidget);
  });

  testWidgets('폭 320에서 긴 제목이어도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final longTitle = '아주 긴 제목의 합동공연' * 4;

    await _pump(
      tester,
      _FakeMyConcertsRepository(
        [
          _concert(
            1,
            '2026-12-20',
            status: ConcertStatus.selling,
            isHost: true,
            startTime: '19:00:00',
            title: longTitle,
          ),
        ],
        past: [_concert(3, '2026-10-02', title: longTitle)],
      ),
      textScale: 2.5,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
