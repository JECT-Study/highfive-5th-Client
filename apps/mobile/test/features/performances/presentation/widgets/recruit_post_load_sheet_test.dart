import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/presentation/widgets/recruit_post_load_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/qr/qr_list_card.dart';

Future<ValueNotifier<RecruitPostLoadChoice?>> _open(
  WidgetTester tester,
  ConcertDetail concert,
) async {
  final result = ValueNotifier<RecruitPostLoadChoice?>(null);
  addTearDown(result.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result.value =
                await showRecruitPostLoadSheet(context, concert: concert),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('좁은 폭에서 공고 불러오기와 수정 선택을 모두 읽을 수 있다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await _open(tester, FakeConcertRepository.sample);
    for (final key in [
      RecruitPostLoadSheet.editKey,
      RecruitPostLoadSheet.loadKey,
    ]) {
      final label = find.descendant(
        of: find.byKey(key),
        matching: find.byType(RichText),
      );
      final paragraph = tester.renderObject<RenderParagraph>(label);
      expect(paragraph.didExceedMaxLines, isFalse);
    }
  });

  testWidgets('공연 정보가 길어도 낮은 화면에서 마지막 버튼까지 스크롤할 수 있다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(620, 360)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    final result = await _open(tester, FakeConcertRepository.sample);
    final action = find.byKey(RecruitPostLoadSheet.loadKey);
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    final rect = tester.getRect(action);
    expect(rect.right, lessThanOrEqualTo(536));
    expect(rect.bottom, lessThanOrEqualTo(326));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(result.value, RecruitPostLoadChoice.load);
  });

  testWidgets('공연 상세의 제목·날짜·장르·장소·대관비를 보인다', (tester) async {
    await _open(tester, FakeConcertRepository.sample);

    final rows = tester.widget<QrListCard>(find.byType(QrListCard)).rows;
    expect(rows.map((row) => row.value), [
      FakeConcertRepository.sample.title,
      '2026.12.20 (일)',
      '록 / 인디',
      '홍대 롤링홀',
      '500,000원',
    ]);
  });

  testWidgets('정해지지 않은 값은 미정으로 보인다', (tester) async {
    await _open(
      tester,
      FakeConcertRepository.sample.copyWith(
        performDate: null,
        place: null,
        rentalFee: null,
      ),
    );

    final rows = tester.widget<QrListCard>(find.byType(QrListCard)).rows;
    expect(rows[1].value, rows[3].value);
    expect(rows[3].value, rows[4].value);
  });

  testWidgets('두 버튼은 각각 불러오기·수정을 돌려준다', (tester) async {
    final result = await _open(tester, FakeConcertRepository.sample);
    await tester.tap(find.byKey(RecruitPostLoadSheet.loadKey));
    await tester.pumpAndSettle();
    expect(result.value, RecruitPostLoadChoice.load);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(RecruitPostLoadSheet.editKey));
    await tester.pumpAndSettle();
    expect(result.value, RecruitPostLoadChoice.edit);
  });
}
