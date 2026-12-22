import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/uploads/data/dto/upload_url_dto.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/data/services/upload_service.dart';
import 'package:highfive/features/uploads/models/upload_failure.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';

/// 서버·저장소 대신 정해진 결과를 돌려주고 받은 값을 기록한다.
class _FakeUploadService extends UploadService {
  _FakeUploadService({
    this.requestError,
    this.putError,
    this.onIssue,
    this.onPut,
  }) : super(Dio(), Dio());

  final void Function()? onIssue;
  final void Function()? onPut;

  final AppException? requestError;
  final AppException? putError;
  UploadUrlRequestDto? request;
  String? putUrl;
  String? putContentType;

  @override
  Future<UploadUrlResponseDto> requestUploadUrl(
    UploadUrlRequestDto request,
  ) async {
    this.request = request;
    onIssue?.call();
    if (requestError case final error?) throw error;
    return const UploadUrlResponseDto(
      uploadUrl: 'https://bucket.test/a.jpg?sig',
      fileUrl: 'https://cdn.test/a.jpg',
      fileKey: 'dev/users/profile/a.jpg',
      expiresAt: '2026-11-27T19:05:00',
    );
  }

  @override
  Future<void> putFile(
    String uploadUrl, {
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    putUrl = uploadUrl;
    onPut?.call();
    putContentType = contentType;
    if (putError case final error?) throw error;
  }
}

Future<String> _upload(UploadRepository repository) => repository.uploadImage(
  purpose: UploadPurpose.userProfile,
  path: '/tmp/a.jpg',
  sizeBytes: 2048,
  contentType: 'image/png',
);

void main() {
  test('주소를 받아 그 주소로 올리고, 저장에 쓸 주소를 돌려준다', () async {
    final service = _FakeUploadService();

    final fileUrl = await _upload(UploadRepository(service));

    expect(service.request?.toJson(), {
      'purpose': 'USER_PROFILE',
      'contentType': 'image/png',
      'fileSize': 2048,
    });
    expect(service.putUrl, 'https://bucket.test/a.jpg?sig');
    expect(service.putContentType, 'image/png');
    expect(fileUrl, 'https://cdn.test/a.jpg');
  });

  test('피드 사진은 주소와 함께 글에 보낼 키를 돌려준다', () async {
    final service = _FakeUploadService();

    final file = await UploadRepository(service).upload(
      purpose: UploadPurpose.feedImage,
      path: '/tmp/a.jpg',
      sizeBytes: 2048,
      contentType: 'image/jpeg',
    );

    expect(service.request?.purpose, 'FEED_IMAGE');
    expect(file.fileKey, 'dev/users/profile/a.jpg');
    expect(file.fileUrl, 'https://cdn.test/a.jpg');
  });

  test('밴드 대표 사진·밴드 사진·공연 포스터는 각자의 용도로 주소를 받는다', () {
    expect(
      UploadUrlRequestDto.purposeOf(UploadPurpose.bandProfile),
      'BAND_PROFILE',
    );
    expect(
      UploadUrlRequestDto.purposeOf(UploadPurpose.bandPhoto),
      'BAND_PHOTO',
    );
    expect(
      UploadUrlRequestDto.purposeOf(UploadPurpose.concertPoster),
      'CONCERT_POSTER',
    );
  });

  test('주소 발급·업로드 오류를 실패 이유로 바꾼다', () async {
    for (final (service, expected) in [
      (
        _FakeUploadService(requestError: const NetworkException()),
        UploadFailureReason.network,
      ),
      (
        _FakeUploadService(
          requestError: const ApiException(statusCode: 400, code: 'COMMON_004'),
        ),
        UploadFailureReason.rejected,
      ),
      (
        _FakeUploadService(putError: const ApiException(statusCode: 403)),
        UploadFailureReason.unknown,
      ),
      (
        _FakeUploadService(putError: const NetworkException()),
        UploadFailureReason.network,
      ),
    ]) {
      await expectLater(
        _upload(UploadRepository(service)),
        throwsA(
          isA<UploadFailure>().having((f) => f.reason, 'reason', expected),
        ),
      );
    }
  });

  for (final afterPut in [false, true]) {
    test('계정이 바뀌면 이전 사진의 ${afterPut ? '완료 URL' : '저장소 전송'}을 버린다', () async {
      var generation = 1;
      void switchAccount() => generation++;
      final service = _FakeUploadService(
        onIssue: afterPut ? null : switchAccount,
        onPut: afterPut ? switchAccount : null,
      );
      final repository = UploadRepository(
        service,
        session: SessionExpiry(currentGeneration: () => generation),
      );
      await expectLater(_upload(repository), throwsA(isA<UploadFailure>()));
      expect(service.putUrl != null, afterPut);
    });
  }

  test('주소 발급이 실패하면 업로드하지 않는다', () async {
    final service = _FakeUploadService(requestError: const NetworkException());

    await expectLater(
      _upload(UploadRepository(service)),
      throwsA(isA<UploadFailure>()),
    );
    expect(service.putUrl, isNull);
  });
}
