import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/widgets/thumbnail_image.dart';

void main() {
  Future<BuildContext> pumpContext(WidgetTester tester) async {
    const target = SizedBox.shrink();
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(devicePixelRatio: 3),
        child: target,
      ),
    );
    return tester.element(find.byWidget(target));
  }

  testWidgets('네트워크 사진은 표시 크기의 두 배, 기기 해상도로 디코딩한다', (tester) async {
    final context = await pumpContext(tester);
    final result = thumbnailImage(
      context,
      const NetworkImage('https://images.example/a.jpg'),
      100,
    ) as ResizeImage;
    expect(result.width, 600);
    expect(result.height, 600);
    expect(result.policy, ResizeImagePolicy.fit);
  });

  testWidgets('이미 크기를 정한 ResizeImage는 다시 감싸지 않는다', (tester) async {
    final context = await pumpContext(tester);
    final source = ResizeImage(
      const NetworkImage('https://images.example/a.jpg'),
      width: 10,
      height: 10,
    );
    expect(thumbnailImage(context, source, 100), same(source));
  });

  testWidgets('네트워크가 아닌 사진은 그대로 돌려준다', (tester) async {
    final context = await pumpContext(tester);
    final file = FileImage(File('unused.jpg'));
    final memory = MemoryImage(Uint8List(0));
    expect(thumbnailImage(context, file, 100), same(file));
    expect(thumbnailImage(context, memory, 100), same(memory));
  });
}
