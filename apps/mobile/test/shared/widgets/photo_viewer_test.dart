import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/photo_viewer.dart';

/// 해석을 기다리지 않고 바로 보이는 사진. 객체마다 다른 사진이다.
class _Photo extends ImageProvider<_Photo> {
  _Photo(this.image);

  final ui.Image image;

  @override
  Future<_Photo> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Photo key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: image.clone())),
      );
}

Future<List<ImageProvider>> _photos(WidgetTester tester, int count) async {
  final image = (await tester.runAsync(
    () => createTestImage(width: 40, height: 30),
  ))!;
  addTearDown(image.dispose);
  return [for (var i = 0; i < count; i++) _Photo(image)];
}

const _photoKey = ValueKey('test_photo');

Future<void> _pump(
  WidgetTester tester,
  List<ImageProvider> photos, {
  int index = 0,
  VoidCallback? onCardTap,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: InkWell(
        onTap: onCardTap,
        child: ZoomablePhoto(
          photos: photos,
          index: index,
          child: const SizedBox.square(key: _photoKey, dimension: 100),
        ),
      ),
    ),
  ),
);

ImageProvider _shown(WidgetTester tester) =>
    tester.widget<Image>(find.byType(Image)).image;

void main() {
  testWidgets('카드 안의 사진을 누르면 카드 이동 대신 고른 사진이 열리고, 닫으면 원래 화면으로 돌아온다', (
    tester,
  ) async {
    var cardTaps = 0;
    final photos = await _photos(tester, 3);
    await _pump(tester, photos, index: 1, onCardTap: () => cardTaps++);

    await tester.tap(find.byKey(_photoKey));
    await tester.pumpAndSettle();
    expect(cardTaps, 0);
    expect(_shown(tester), photos[1]);
    expect(
      tester.getSize(find.byType(PhotoViewer)),
      tester.view.physicalSize / tester.view.devicePixelRatio,
    );

    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(_shown(tester), photos[2]);

    await tester.tap(find.byKey(PhotoViewer.closeKey));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewer), findsNothing);
    expect(find.byKey(_photoKey), findsOneWidget);
  });

  testWidgets('확대한 사진을 옆으로 밀면 다음 장으로 넘어가지 않고, 원래 크기로 줄이면 다시 넘어간다', (
    tester,
  ) async {
    final photos = await _photos(tester, 2);
    await _pump(tester, photos);
    await tester.tap(find.byKey(_photoKey));
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(PageView));

    Future<void> pinch(double from, double to) async {
      final left = await tester.startGesture(center - Offset(from, 0));
      final right = await tester.startGesture(center + Offset(from, 0));
      for (var step = 1; step <= 10; step++) {
        final offset = Offset(from + (to - from) * step / 10, 0);
        await left.moveTo(center - offset);
        await right.moveTo(center + offset);
        await tester.pump();
      }
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
    }

    await pinch(40, 160);
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(_shown(tester), photos[0]);

    await pinch(300, 20);
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(_shown(tester), photos[1]);
  });

  testWidgets('사진이 없으면 누를 수 없고 카드가 탭을 받는다', (tester) async {
    var cardTaps = 0;
    await _pump(tester, const [], onCardTap: () => cardTaps++);
    await tester.tap(find.byKey(_photoKey));
    await tester.pumpAndSettle();
    expect(cardTaps, 1);
    expect(find.byType(PhotoViewer), findsNothing);
  });
}
