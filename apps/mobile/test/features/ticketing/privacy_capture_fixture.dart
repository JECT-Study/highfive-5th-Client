import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const privacySurfaceKey = ValueKey('ticketPrivacyprivacySurfaceKey');
const _output = String.fromEnvironment('TICKET_PRIVACY_CAPTURES');

Future<void> capturePrivacyFrame(
  WidgetTester tester,
  String state,
  int width,
) async {
  expect(tester.takeException(), isNull);
  if (_output.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(privacySurfaceKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('PNG export failed');
      final file = File('$_output/$state-$width-light.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  });
}

Future<void> loadPrivacyFonts() async {
  final fonts = FontLoader('Pretendard');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    fonts.addFont(
      rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
    );
  }
  await fonts.load();
}
