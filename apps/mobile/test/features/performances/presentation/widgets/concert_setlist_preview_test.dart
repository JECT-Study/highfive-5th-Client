import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_genre_label.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_section.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_setlist_preview.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_typography.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';

const _host = ConcertParticipant(
  bandId: 3,
  name: '소음공장',
  isHost: true,
  genres: ['ROCK', 'ETC'],
  genreCustomName: ' 시티팝 ',
  memberCount: 4,
  setlistPreview: ['첫눈', '늦은 귀가', '정류장'],
  setlistTotalCount: 4,
);

const _guest = ConcertParticipant(
  bandId: 7,
  name: '오프비트',
  isHost: false,
  genres: ['ETC'],
  setlistTotalCount: 0,
);

/// Figma 화면 폭 375에서 라인업 구역만 그린다.
Future<void> _pump(
  WidgetTester tester, {
  List<ConcertParticipant> teams = const [_host, _guest],
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(375, 1200);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(child: ConcertSetlistPreview(teams: teams)),
      ),
    ),
  );
}

List<Rect> _rects(WidgetTester tester, Finder finder) => [
  for (var i = 0; i < finder.evaluate().length; i++)
    tester.getRect(finder.at(i)),
];

/// 테스트 기본 글꼴은 글자가 넓어 짧은 안내도 줄을 채운다. 실제 글꼴로 재야 폭이 글자에 따라 줄어드는지 보인다.
Future<void> _loadPretendard() async {
  final loader = FontLoader(AppFontFamily.pretendard);
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(
      rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
    );
  }
  await loader.load();
}

void main() {
  setUpAll(_loadPretendard);

  testWidgets('시각이 없는 팀은 한 시점 아래 쌓고 시간과 점은 첫 카드 옆에만 둔다', (tester) async {
    await _pump(tester);

    final cards = _rects(tester, find.byType(ShowLineupItem));
    expect(cards, hasLength(2));
    // Figma 2220:137235 WrapList: 카드는 x90, 폭 265.
    for (final rect in cards) {
      expect(rect.left, 90);
      expect(rect.width, 265);
    }
    expect(cards[1].top - cards[0].bottom, AppSpacing.x3_5);

    final start = tester.getRect(
      find.byKey(ConcertSetlistPreview.startMarkerKey),
    );
    expect(start.size, const Size.square(8));
    expect(start.center, Offset(72, cards[0].top + 24.5));
    final time = tester.getRect(find.byKey(ConcertSetlistPreview.timeLabelKey));
    expect(time.left, 20);
    expect(time.center.dy, closeTo(start.center.dy, 0.01));
  });

  testWidgets('카드에는 받은 장르·인원·곡 수만 싣고 모르는 인원은 만들지 않는다', (tester) async {
    await _pump(tester);

    final cards = tester
        .widgetList<ShowLineupItem>(find.byType(ShowLineupItem))
        .toList();
    expect(cards.first.details, [
      concertGenreLabel('ROCK'),
      concertGenreLabel('ETC', genreCustomName: ' 시티팝 '),
      '4명',
      '4곡',
    ]);
    expect(cards.first.setList, _host.setlistPreview);
    expect(cards.first.setListMoreLabel, '+1');
    expect(cards.last.details, [concertGenreLabel('ETC'), '0곡']);
    expect(cards.last.setListMoreLabel, isNull);
    expect(cards.map((card) => card.roleLabel != null), [true, false]);
  });

  testWidgets('곡 수를 모르는 팀은 빼고 라인업 팀 수를 머리글에 싣는다', (tester) async {
    await _pump(
      tester,
      teams: const [
        _host,
        _guest,
        ConcertParticipant(bandId: 9, name: '이전 응답', isHost: false),
      ],
    );

    expect(find.byType(ShowLineupItem), findsNWidgets(2));
    expect(
      tester.widget<ConcertSection>(find.byType(ConcertSection)).summary,
      contains('2팀'),
    );
  });

  testWidgets('주최 태그와 곡 태그는 카드 표면과 구분되는 시안 색을 쓴다', (tester) async {
    await _pump(tester);
    final colors = AppTheme.light.extension<AppColors>()!;

    // 이름 옆 역할 태그가 곡 태그보다 먼저 그려진다.
    final tags = tester
        .widgetList<AppTag>(
          find.descendant(
            of: find.byType(ShowLineupItem).first,
            matching: find.byType(AppTag),
          ),
        )
        .toList();
    expect(tags, hasLength(1 + _host.setlistPreview.length));
    expect(tags.first.backgroundColor, colors.fillEmphasis);
    expect(tags.first.foregroundColor, colors.labelNormal);
    expect(
      tags.skip(1).map((tag) => tag.backgroundColor),
      everyElement(colors.backgroundNormal),
    );
  });
}
