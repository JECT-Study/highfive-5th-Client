import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';
import 'package:highfive/shared/widgets/show/show_meta_text.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  testWidgets('운영 카드의 날짜·지역·팀 수는 한 줄로 배치하고 포스터와 집계의 좌우선을 맞춘다', (tester) async {
    const details = ['10.12(월)', '서울 마포구', '3팀'];
    const stats = [
      (label: '신청', value: '30'),
      (label: '입금 대기', value: '10'),
      (label: '다음 일정', value: '10.18 리허설'),
    ];
    await _pump(
      tester,
      const SizedBox(
        width: 335,
        child: HomeShowCard(
          title: '테스트 공연',
          statusLabel: '판매 중',
          details: details,
          stats: stats,
        ),
      ),
    );
    final bounds = tester.getRect(find.byType(HomeShowCard));
    final poster = tester.getRect(
      find.byKey(const ValueKey('homeShowCard_poster')),
    );
    expect(poster.left - bounds.left, 15);
    expect(poster.size, const Size(124, 155));
    expect(
      tester.widget<ShowMetaText>(find.byType(ShowMetaText)).items,
      details,
    );
    expect(tester.getRect(find.text(stats.first.value)).left - poster.left, 12);
    expect(
      tester.getRect(find.text(stats.last.value)).right,
      bounds.right - 27,
    );
    expect(bounds.height, HomeShowCard.height);
    // 설명은 칸 위, 값은 칸 아래에 붙는다 (Figma 3300:100520).
    for (final stat in stats) {
      final tile = tester.getRect(
        find
            .ancestor(
              of: find.text(stat.label),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(tile.height, 99);
      expect(tester.getRect(find.text(stat.label)).top - tile.top, 12);
      expect(tile.bottom - tester.getRect(find.text(stat.value)).bottom, 12);
    }
  });

  testWidgets('공연 추가 카드는 밝은 본문색 바탕과 반전 글자색을 쓴다', (tester) async {
    const label = '다음 공연';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: const Scaffold(
          body: SizedBox(
            width: 335,
            child: HomeShowAddCard(label: label, onTap: null),
          ),
        ),
      ),
    );
    final card = find.byType(HomeShowAddCard);
    final colors = tester.element(card).colors;
    final surface = tester.widget<Material>(
      find.descendant(of: card, matching: find.byType(Material)),
    );
    expect(surface.color, colors.labelNormal);
    expect(
      tester.widget<Text>(find.text(label)).style!.color,
      colors.onEmphasis,
    );
    expect(tester.getSize(card).height, HomeShowAddCard.minHeight);
  });

  testWidgets('변형마다 포스터·숫자 칸·밴드 목록 중 그 변형의 부품만 보인다', (tester) async {
    const List<HomeShowStat> stats = [(label: '신청', value: '30')];
    const List<HomeShowBand> bands = [(name: '오프비트', image: null)];
    final poster = find.byKey(const ValueKey('homeShowCard_poster'));

    for (final (type, showsPoster, showsStat, showsBand) in [
      (HomeShowCardType.summary, true, true, false),
      (HomeShowCardType.ticket, true, false, true),
      (HomeShowCardType.dDay, false, true, false),
    ]) {
      await _pump(
        tester,
        HomeShowCard(
          type: type,
          statusLabel: '상태',
          title: '공연',
          stats: stats,
          bands: bands,
        ),
      );

      expect(
        poster,
        showsPoster ? findsOneWidget : findsNothing,
        reason: '$type 포스터',
      );
      expect(
        find.text('신청'),
        showsStat ? findsOneWidget : findsNothing,
        reason: '$type 숫자 칸',
      );
      expect(
        find.text('오프비트'),
        showsBand ? findsOneWidget : findsNothing,
        reason: '$type 밴드',
      );
    }
  });

  testWidgets('아래 버튼은 각자의 콜백을 부르고, 나머지 자리를 누르면 onTap을 부른다', (tester) async {
    final calls = <String>[];
    await _pump(
      tester,
      HomeShowCard(
        type: HomeShowCardType.dDay,
        statusLabel: '공연 당일',
        title: '오늘 공연',
        secondaryLabel: 'QR',
        onSecondaryPressed: () => calls.add('secondary'),
        primaryLabel: '입장 시작',
        onPrimaryPressed: () => calls.add('primary'),
        onTap: () => calls.add('card'),
      ),
    );

    await tester.tap(find.widgetWithText(AppButton, 'QR'));
    await tester.tap(find.widgetWithText(AppButton, '입장 시작'));
    await tester.tap(find.text('오늘 공연'));

    expect(calls, ['secondary', 'primary', 'card']);
  });

  testWidgets('추가 카드는 누르면 onTap을 부르고, onTap이 없으면 비활성 버튼으로 읽힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pump(tester, HomeShowAddCard(label: '공연 열기', onTap: () => taps++));

    await tester.tap(find.byType(HomeShowAddCard));
    expect(taps, 1);

    await _pump(tester, const HomeShowAddCard(label: '공연 열기', onTap: null));
    expect(
      tester.getSemantics(find.byType(HomeShowAddCard)),
      isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
    );
    semantics.dispose();
  });
}
