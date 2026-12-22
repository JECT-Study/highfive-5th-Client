import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/features/uploads/models/uploaded_file.dart';

PickedPhoto pickedPhotoSample(
  String name, {
  int sizeBytes = 2048,
  String? contentType = 'image/jpeg',
}) => PickedPhoto(
  path: '/qa/$name.jpg',
  sizeBytes: sizeBytes,
  contentType: contentType,
);

/// 앨범·카메라 대신 [next]가 정한 결과를 준다. 기본은 취소(null)다.
class FakePhotoPicker implements PhotoPicker {
  Future<PickedPhoto?> Function(PhotoSource source) next = (_) async => null;
  final sources = <PhotoSource>[];

  @override
  Future<PickedPhoto?> pick(PhotoSource source) {
    sources.add(source);
    return next(source);
  }
}

/// 저장소 대신 파일 경로로 만든 키를 준다. [onUpload]로 기다리게 하거나 실패시킨다.
class FakePhotoUploads implements UploadRepository {
  Future<void> Function(String path) onUpload = (_) async {};
  final uploaded = <(UploadPurpose, String, int, String)>[];

  static String keyOf(String path) => 'dev/feeds/images$path';

  @override
  Future<UploadedFile> upload({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    uploaded.add((purpose, path, sizeBytes, contentType));
    await onUpload(path);
    return (fileUrl: 'https://cdn.test$path', fileKey: keyOf(path));
  }

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) => throw UnimplementedError();
}
