import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/di/locator.dart';
import '../core/network/auth_interceptor.dart';
import '../core/network/dio_client.dart';
import '../core/network/session_expiry.dart';
import '../core/sdk/link_opener.dart';
import '../core/sdk/photo_picker.dart';
import '../core/sdk/share_sheet.dart';
import '../core/storage/secure_store.dart';
import '../features/auth/data/repositories/auth_repository.dart';
import '../features/auth/data/repositories/session_repository.dart';
import '../features/auth/data/repositories/profile_repository.dart';
import '../features/auth/data/repositories/terms_repository.dart';
import '../features/auth/data/services/auth_service.dart';
import '../features/auth/data/services/google_auth_service.dart';
import '../features/auth/data/services/kakao_auth_service.dart';
import '../features/auth/data/services/profile_service.dart';
import '../features/auth/data/services/terms_service.dart';
import '../features/bands/data/repositories/band_join_repository.dart';
import '../features/bands/data/repositories/band_profile_repository.dart';
import '../features/bands/data/repositories/band_repository.dart';
import '../features/bands/data/repositories/fake_band_join_repository.dart';
import '../features/bands/data/repositories/fake_band_profile_repository.dart';
import '../features/bands/data/services/band_service.dart';
import '../features/performances/data/repositories/concert_creation_repository.dart';
import '../features/performances/data/repositories/concert_edit_repository.dart';
import '../features/performances/data/repositories/concert_participants_repository.dart';
import '../features/performances/data/repositories/concert_repository.dart';
import '../features/performances/data/repositories/fake_concert_management_repository.dart';
import '../features/performances/data/repositories/concert_management_repository.dart';
import '../features/performances/data/repositories/host_band_repository.dart';
import '../features/performances/data/repositories/local_concert_creation_repository.dart';
import '../features/performances/data/repositories/my_concerts_repository.dart';
import '../features/performances/data/services/concert_detail_service.dart';
import '../features/performances/data/services/concert_edit_service.dart';
import '../features/uploads/data/repositories/upload_repository.dart';
import '../features/uploads/data/services/upload_service.dart';
import 'env.dart';

/// 앱 공통 객체를 생성·연결한다. 앱 시작 시 한 번만 호출한다.
///
/// - 앱 전체가 공유하는 Service·Repository 등만 등록한다.
/// - ViewModel(Notifier)은 Riverpod이 관리하므로 등록하지 않는다.
/// - 다른 코드는 getIt을 직접 조회하지 않고 연결 Provider를 거친다.
void setupDi(AppEnv env) {
  getIt
    ..registerSingleton<AppEnv>(env)
    ..registerSingleton<FlutterSecureStorage>(const FlutterSecureStorage())
    ..registerSingleton<SharedPreferencesAsync>(SharedPreferencesAsync());
  getIt
    ..registerLazySingleton(() => SecureStore(getIt<FlutterSecureStorage>()))
    ..registerLazySingleton(SessionExpiry.new)
    // API 호출용 Dio. 토큰을 붙이고 만료되면 재발급한다.
    // 재발급·재시도는 인터셉터가 없는 Dio로 보낸다.
    ..registerLazySingleton<Dio>(
      () => createDio(baseUrl: env.apiBaseUrl)
        ..interceptors.add(
          AuthInterceptor(
            store: getIt<SecureStore>(),
            plainDio: createDio(baseUrl: env.apiBaseUrl),
            expiry: getIt<SessionExpiry>(),
          ),
        ),
    )
    ..registerLazySingleton(() => SessionRepository(getIt<SecureStore>()))
    ..registerLazySingleton(() => AuthService(getIt<Dio>()))
    ..registerLazySingleton(KakaoAuthService.new)
    ..registerLazySingleton(
      () => GoogleAuthService(
        iosClientId: env.googleIosClientId,
        serverClientId: env.googleServerClientId,
      ),
    )
    ..registerLazySingleton(
      () => AuthRepository(
        getIt<AuthService>(),
        getIt<KakaoAuthService>(),
        getIt<GoogleAuthService>(),
      ),
    )
    ..registerLazySingleton(() => TermsService(getIt<Dio>()))
    ..registerLazySingleton(() => TermsRepository(getIt<TermsService>()))
    ..registerLazySingleton(() => ProfileService(getIt<Dio>()))
    ..registerLazySingleton(() => ProfileRepository(getIt<ProfileService>()))
    ..registerLazySingleton(() => BandService(getIt<Dio>()))
    ..registerLazySingleton(() => BandRepository(getIt<BandService>()))
    // 명세 없음: 합류 API가 생기면 실제 구현으로 이 등록만 바꾼다 (docs/api/band-join.md).
    // prod에서는 가짜 밴드를 노출하지 않아 모든 코드가 "없는 코드"다.
    ..registerLazySingleton<BandJoinRepository>(
      () => FakeBandJoinRepository(
        invites: env.isDev ? FakeBandJoinRepository.devInvites : const {},
      ),
    )
    ..registerLazySingleton(() => PhotoPicker(ImagePicker()))
    ..registerLazySingleton(ShareSheet.new)
    ..registerLazySingleton(
      () => UploadService(getIt<Dio>(), createStorageDio()),
    )
    ..registerLazySingleton(() => UploadRepository(getIt<UploadService>()))
    // 라인업 조회 초안도 아직 미배포. 실 API 연결 시 이 등록만 교체한다.
    ..registerLazySingleton<ConcertParticipantsRepository>(
      UnavailableConcertParticipantsRepository.new,
    )
    // 조회와 쓰기를 같은 세션 저장소로 묶는다. 세션 Provider가 factory를 한 번씩 만든다.
    ..registerFactory<ConcertManagementRepository>(
      () => FakeConcertManagementRepository(
        getIt<ConcertRepository>(),
        getIt<ConcertParticipantsRepository>(),
      ),
    )
    ..registerLazySingleton(() => ConcertDetailService(getIt<Dio>()))
    ..registerLazySingleton<MyConcertsRepository>(
      UnavailableMyConcertsRepository.new,
    )
    ..registerLazySingleton(() => ConcertEditService(getIt<Dio>()))
    ..registerLazySingleton<ConcertRepository>(
      () => RemoteConcertRepository(getIt<ConcertDetailService>()),
    )
    ..registerLazySingleton<ConcertEditRepository>(
      () => RemoteConcertEditRepository(getIt<ConcertEditService>()),
    )
    ..registerLazySingleton(LocalConcertCreationRepository.new)
    ..registerLazySingleton(
      () => ConcertCreationRepository(
        local: getIt<LocalConcertCreationRepository>(),
      ),
    )
    // 명세 없음: 밴드 조회 API가 생기면 실제 구현으로 이 등록만 바꾼다.
    // 기본 앱 실서버 POST 비활성, 인증된 dev 환경 미검증.
    // 임시 밴드는 로컬 생성으로만 보낸다. prod에서는 임시 목록도 노출하지 않는다.
    ..registerLazySingleton<HostBandRepository>(
      () => FakeHostBandRepository(
        bands: env.isDev ? FakeHostBandRepository.devBands : const [],
      ),
    )
    // 명세 없음: 밴드 프로필 API가 생기면 실제 구현으로 이 등록만 바꾼다 (docs/api/band-profile.md).
    // prod에서는 가짜 밴드를 노출하지 않아 모든 밴드가 "찾을 수 없음"이다.
    ..registerLazySingleton<BandProfileRepository>(
      () => FakeBandProfileRepository(
        profiles: env.isDev ? FakeBandProfileRepository.devProfiles : const {},
      ),
    )
    ..registerLazySingleton(LinkOpener.new);
}
