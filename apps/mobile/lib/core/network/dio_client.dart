import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/secure_store.dart';
import 'api_log_interceptor.dart';
import 'auth_interceptor.dart';

/// 앱 공통 Dio. 인증 API 요청은 호출 시점의 로그인 세대를 함께 기록한다.
Dio createDio({required String baseUrl, SecureStore? sessionStore}) {
  final dio = Dio(
    _ApiOptions(
      sessionStore: sessionStore,
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  if (kDebugMode) {
    // 메서드·경로·상태만 기록한다.
    dio.interceptors.add(ApiLogInterceptor());
  }
  return dio;
}

/// Dio는 인터셉터를 실행하기 전에 기본 extra를 요청별로 복사한다.
class _ApiOptions extends BaseOptions {
  _ApiOptions({
    required this.sessionStore,
    required super.baseUrl,
    required super.connectTimeout,
    required super.receiveTimeout,
  });

  final SecureStore? sessionStore;

  @override
  Map<String, dynamic> get extra {
    final extra = super.extra;
    if (sessionStore case final store?) {
      extra[AuthInterceptor.sessionGenerationKey] = store.sessionGeneration;
    }
    return extra;
  }
}

/// 파일 저장소(S3)에 presigned URL로 직접 올리는 Dio. 주소에 서명이 들어 있으므로
/// 토큰 인터셉터를 붙이지 않고(명세: Authorization 헤더 없음) 로그도 찍지 않는다.
Dio createStorageDio() => Dio(
  BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    sendTimeout: const Duration(seconds: 60),
    receiveTimeout: const Duration(seconds: 20),
  ),
);
