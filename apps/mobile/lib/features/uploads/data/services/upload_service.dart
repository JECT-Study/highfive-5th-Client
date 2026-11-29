import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/upload_url_dto.dart';

/// 업로드 URL 발급(우리 서버)과 파일 업로드(저장소) 호출 (docs/api/profile.md).
/// 오류는 `AppException`으로 바꿔 던진다.
class UploadService {
  UploadService(this._api, this._storage);

  /// 우리 서버용. `AuthInterceptor`가 토큰을 붙인다.
  final Dio _api;

  /// 저장소용 (`createStorageDio`). 토큰·로그 없음.
  final Dio _storage;

  /// 저장소에 직접 올릴 임시 주소를 받는다.
  Future<UploadUrlResponseDto> requestUploadUrl(
    UploadUrlRequestDto request,
  ) async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/api/v1/uploads/presigned-url',
        data: request.toJson(),
      );
      return ApiResponse.fromJson(
        response.data!,
        (data) => UploadUrlResponseDto.fromJson(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// [uploadUrl]에 파일을 `PUT`한다. `Content-Type`은 발급 요청과 같은 값이어야 서명이 맞는다.
  Future<void> putFile(
    String uploadUrl, {
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    try {
      final response = await _storage.putUri<void>(
        Uri.parse(uploadUrl),
        data: File(path).openRead(),
        options: Options(
          contentType: contentType,
          headers: {Headers.contentLengthHeader: sizeBytes},
        ),
      );
      if (kDebugMode) {
        debugPrint(
          '[Upload] 저장소 업로드 성공: HTTP ${response.statusCode}, '
          '$contentType, $sizeBytes bytes',
        );
      }
    } on DioException catch (error) {
      if (kDebugMode) debugPrint('[Upload] 저장소 업로드 실패: ${describe(error)}');
      throw mapDioException(error);
    }
  }

  /// 저장소 업로드 실패를 로그용 한 줄로. 주소·본문에는 서명이 들어 있어 찍지 않고
  /// 오류 종류·HTTP 상태·S3 오류 코드(`<Code>`)만 남긴다.
  /// 예: `badResponse, HTTP 403, S3 SignatureDoesNotMatch` · `connectionError, Failed host lookup`
  @visibleForTesting
  static String describe(DioException error) {
    final body = error.response?.data;
    final s3Code = body is String
        ? RegExp('<Code>([^<]+)</Code>').firstMatch(body)?.group(1)
        : null;
    final cause = error.error;
    return [
      error.type.name,
      if (error.response?.statusCode case final status?) 'HTTP $status',
      if (s3Code != null) 'S3 $s3Code',
      if (error.type == DioExceptionType.connectionError &&
          cause is SocketException)
        cause.message,
    ].join(', ');
  }
}
