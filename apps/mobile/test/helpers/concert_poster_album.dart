import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/photo_picker.dart';

class TestPosterAlbum implements PhotoPicker {
  final selected = const PickedPhoto(
    path: '/qa/selected-poster.png',
    sizeBytes: 48,
    contentType: 'image/png',
  );

  FileImage get preview => FileImage(File(selected.path));

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    expect(source, PhotoSource.album);
    return selected;
  }
}

// 기기 앨범과 원격 URL 대신 캐시에 넣은 한 프레임을 사용한다.
void cachePosterImage(ImageProvider key) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(1, 1);
  picture.dispose();
  PaintingBinding.instance.imageCache.putIfAbsent(
    key,
    () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
  );
  addTearDown(() => PaintingBinding.instance.imageCache.evict(key));
}
