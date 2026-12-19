import 'dart:typed_data';

import 'package:gal/gal.dart';

enum ImageSaveResult { saved, denied, storageFull, failed }

/// 사진 추가만 요청한다. 사용자의 다른 사진을 읽거나 앨범을 만들지 않는다.
class ImageGallery {
  const ImageGallery();

  Future<ImageSaveResult> savePng(
    Uint8List bytes, {
    required String name,
  }) async {
    try {
      if (!await Gal.requestAccess()) return ImageSaveResult.denied;
      await Gal.putImageBytes(bytes, name: name);
      return ImageSaveResult.saved;
    } on GalException catch (error) {
      return switch (error.type) {
        GalExceptionType.accessDenied => ImageSaveResult.denied,
        GalExceptionType.notEnoughSpace => ImageSaveResult.storageFull,
        _ => ImageSaveResult.failed,
      };
    } catch (_) {
      return ImageSaveResult.failed;
    }
  }
}
