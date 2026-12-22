import '../../../../core/error/app_exception.dart';
import '../../../../core/network/session_expiry.dart';
import '../../models/upload_failure.dart';
import '../../models/upload_purpose.dart';
import '../../models/uploaded_file.dart';
import '../dto/upload_url_dto.dart';
import '../services/upload_service.dart';

/// 기기 안의 사진을 저장소에 올리고 저장 API에 보낼 주소나 키를 돌려준다.
/// 개인·밴드 사진, 공연 포스터, 피드 사진이 같이 쓴다. 실패는 [UploadFailure]로 바꿔 던진다.
class UploadRepository {
  UploadRepository(this._service, {this._session});

  final UploadService _service;
  final SessionExpiry? _session;

  /// [upload]와 같고 주소만 돌려준다.
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async => (await upload(
    purpose: purpose,
    path: path,
    sizeBytes: sizeBytes,
    contentType: contentType,
  )).fileUrl;

  /// 주소 발급 → 저장소 업로드. 어느 쪽이 실패해도 다음 시도는 주소 발급부터 다시 한다.
  Future<UploadedFile> upload({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    final generation = _session?.sessionGeneration;
    try {
      final url = await _service.requestUploadUrl(
        UploadUrlRequestDto(
          purpose: UploadUrlRequestDto.purposeOf(purpose),
          contentType: contentType,
          fileSize: sizeBytes,
        ),
      );
      _checkSession(generation);
      await _service.putFile(
        url.uploadUrl,
        path: path,
        sizeBytes: sizeBytes,
        contentType: contentType,
      );
      _checkSession(generation);
      return (fileUrl: url.fileUrl, fileKey: url.fileKey);
    } on AppException catch (error) {
      throw UploadFailure(_reasonOf(error), error);
    }
  }

  // 저장소 PUT에는 인증 인터셉터가 없으므로 로그인 세대를 직접 확인한다.
  void _checkSession(int? generation) {
    if (_session?.sessionGeneration != generation) {
      throw const UploadFailure(UploadFailureReason.unknown);
    }
  }

  static UploadFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => UploadFailureReason.network,
    ApiException(code: 'COMMON_004') => UploadFailureReason.rejected,
    ApiException() || UnknownApiException() => UploadFailureReason.unknown,
  };
}
