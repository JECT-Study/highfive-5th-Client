import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_thumbnail.dart';

void main() {
  testWidgets('공연 미리보기는 원본 비율을 유지하고 기기 해상도에 맞게 디코딩 크기를 제한한다', (tester) async {
    const url = 'https://images.example/preview.jpg';
    const target = SizedBox.shrink();
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(devicePixelRatio: 3),
        child: target,
      ),
    );
    final context = tester.element(find.byWidget(target));
    final band = concertBandThumbnail(context, url) as ResizeImage;
    final poster = concertPosterThumbnail(context, url) as ResizeImage;
    expect(band.width, 288);
    expect(poster.width, 600);
    for (final image in [band, poster]) {
      expect(image.height, image.width);
      expect(image.policy, ResizeImagePolicy.fit);
      expect(image.allowUpscaling, isFalse);
    }
    expect(concertBandThumbnail(context, ''), isNull);
    expect(concertPosterThumbnail(context, null), isNull);
  });
}
