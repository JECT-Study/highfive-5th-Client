import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/models/band_preview.dart';
import 'package:highfive/features/bands/presentation/widgets/band_preview_summary.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';

const BandPreview _band = (
  id: 12,
  name: '소음공장',
  profileImageUrl: null,
  leaderNickname: '김스피커',
  genres: ['록', '인디'],
  careerLevel: '1~3년 연주',
  introduction: '홍대에서 활동하는 4인조 락 밴드예요.',
);

Future<void> _pump(WidgetTester tester, BandPreview band) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: BandPreviewSummary(band: band)),
  ),
);

List<String> _tags(WidgetTester tester) => [
  for (final tag in tester.widgetList<AppRoundTag>(find.byType(AppRoundTag)))
    tag.label,
];

void main() {
  testWidgets('이름·대표자·장르와 연주 기간 태그·소개를 보인다', (tester) async {
    await _pump(tester, _band);

    expect(find.text('소음공장'), findsOneWidget);
    expect(find.text('김스피커'), findsOneWidget);
    expect(_tags(tester), ['록/인디', '1~3년 연주']);
    expect(find.text('홍대에서 활동하는 4인조 락 밴드예요.'), findsOneWidget);
  });

  testWidgets('대표자·장르·연주 기간·소개가 없으면 그 자리를 숨긴다', (tester) async {
    await _pump(tester, (
      id: 12,
      name: '소음공장',
      profileImageUrl: null,
      leaderNickname: null,
      genres: const <String>[],
      careerLevel: null,
      introduction: '',
    ));

    expect(find.text('소음공장'), findsOneWidget);
    expect(find.byType(AppRoundTag), findsNothing);
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('사진을 못 불러와도 빈 동그라미로 남는다', (tester) async {
    await _pump(tester, (
      id: _band.id,
      name: _band.name,
      profileImageUrl: 'https://example.com/missing.png',
      leaderNickname: _band.leaderNickname,
      genres: _band.genres,
      careerLevel: _band.careerLevel,
      introduction: _band.introduction,
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).image, isA<ResizeImage>());
  });
}
