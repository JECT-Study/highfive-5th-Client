import '../../../../core/sdk/photo_picker.dart';
import '../../../uploads/data/repositories/upload_repository.dart';
import '../../../uploads/models/upload_failure.dart';
import '../../../uploads/models/upload_purpose.dart';
import '../../models/concert_poster_rules.dart';

/// 같은 폼에서 공연 저장만 재시도하면 이미 업로드된 사진 주소를 사용한다.
class ConcertPosterUpload {
  ({PickedPhoto photo, String url})? _uploaded;

  Future<String> upload(PickedPhoto photo, UploadRepository repository) async {
    final uploaded = _uploaded;
    if (uploaded != null && identical(photo, uploaded.photo)) {
      return uploaded.url;
    }
    final type = photo.contentType;
    if (type == null || validateConcertPoster(photo.sizeBytes, type) != null) {
      throw const UploadFailure(UploadFailureReason.rejected);
    }
    final url = await repository.uploadImage(
      purpose: UploadPurpose.concertPoster,
      path: photo.path,
      sizeBytes: photo.sizeBytes,
      contentType: type,
    );
    final uri = Uri.tryParse(url);
    if (url.length > 500 ||
        uri == null ||
        !(uri.isScheme('https') || uri.isScheme('http')) ||
        uri.host.isEmpty) {
      throw const UploadFailure(UploadFailureReason.unknown);
    }
    _uploaded = (photo: photo, url: url);
    return url;
  }
}
