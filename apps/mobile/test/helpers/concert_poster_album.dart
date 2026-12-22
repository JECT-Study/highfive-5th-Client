import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/features/uploads/models/uploaded_file.dart';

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

class TestPosterUploads implements UploadRepository {
  static const fileUrl = 'https://images.example/new-poster.png';
  final uploaded = <(UploadPurpose, String, int, String)>[];

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    uploaded.add((purpose, path, sizeBytes, contentType));
    return fileUrl;
  }

  @override
  Future<UploadedFile> upload({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) => throw UnimplementedError();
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
