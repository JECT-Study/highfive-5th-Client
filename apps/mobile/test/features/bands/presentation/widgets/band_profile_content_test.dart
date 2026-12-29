import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/widgets/band_profile_content.dart';
import 'package:highfive/features/bands/presentation/widgets/band_profile_sections.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/photo_viewer.dart';

final _media = <BandMedia>[
  const BandMedia.video(url: 'https://youtu.be/a1B2c3'),
  const BandMedia.video(url: 'https://www.instagram.com/reel/g7H8'),
  for (var i = 0; i < 6; i++)
    BandMedia.photo(imageUrl: 'https://example.test/$i.jpg'),
];

BandProfile _profile({required bool mine}) =>
    BandProfile(bandId: 1, name: '롹롹', isMyBand: mine, media: _media);

Future<void> _pump(WidgetTester tester, BandProfile profile) =>
    tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.concertDark,
          home: Scaffold(
            body: SingleChildScrollView(
              child: BandProfileContent(
                profile: profile,
                today: DateTime(2026, 12, 30),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  test('영상 주소의 서비스 이름과 줄에 보일 주소를 만든다', () {
    expect(bandVideoPlatform('https://youtu.be/a1B2c3'), '유튜브');
    expect(bandVideoPlatform('https://www.youtube.com/watch?v=1'), '유튜브');
    expect(bandVideoPlatform('https://www.instagram.com/reel/g7H8'), '인스타그램');
    expect(bandVideoPlatform('https://www.example.com/v'), 'example.com');
    expect(
      bandVideoDisplayUrl('https://www.instagram.com/reel/g7H8'),
      'instagram.com/reel/g7H8',
    );
  });

  testWidgets('내 밴드는 영상 줄과 사진 4칸(넘치면 +N)을 나눠 보인다', (tester) async {
    await _pump(tester, _profile(mine: true));

    expect(find.byType(BandMediaSection), findsNothing);
    final videos = tester.widget<BandVideosSection>(
      find.byType(BandVideosSection),
    );
    expect(videos.videos, hasLength(2));
    final photos = tester.widget<BandPhotosSection>(
      find.byType(BandPhotosSection),
    );
    expect(photos.photos, hasLength(6));
    // 6장 중 3장을 보이고 4번째 칸에 남은 3장을 +3으로 보인다.
    expect(find.text('+3'), findsOneWidget);
  });

  testWidgets('사진 칸을 누르면 그 사진부터 크게 띄운다', (tester) async {
    await _pump(tester, _profile(mine: true));

    final tile = find
        .descendant(
          of: find.byType(BandPhotosSection),
          matching: find.byType(InkWell),
        )
        .at(2); // 0: 전체 보기, 1·2…: 칸
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final viewer = tester.widget<PhotoViewer>(find.byType(PhotoViewer));
    expect(viewer.photos, hasLength(6));
    expect(viewer.initialIndex, 1);
  });

  testWidgets('다른 팀은 기존처럼 사진·영상을 한 줄로 넘겨 본다', (tester) async {
    await _pump(tester, _profile(mine: false));

    expect(find.byType(BandMediaSection), findsOneWidget);
    expect(find.byType(BandVideosSection), findsNothing);
    expect(find.byType(BandPhotosSection), findsNothing);
  });
}
