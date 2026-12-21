import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics/analytics.dart';
import '../core/analytics/mixpanel_analytics.dart';
import '../core/push/push_service.dart';
import '../core/di/locator.dart';
import '../core/network/auth_interceptor.dart';
import '../core/network/dio_client.dart';
import '../core/network/session_expiry.dart';
import '../core/sdk/image_gallery.dart';
import '../core/sdk/link_opener.dart';
import '../core/sdk/photo_picker.dart';
import '../core/sdk/share_sheet.dart';
import '../core/storage/secure_store.dart';
import '../features/account/data/repositories/account_repository.dart';
import '../features/account/data/repositories/dev_mock_account_repository.dart';
import '../features/account/data/services/account_service.dart';
import '../features/auth/data/repositories/auth_repository.dart';
import '../features/auth/data/repositories/session_repository.dart';
import '../features/auth/data/repositories/profile_repository.dart';
import '../features/auth/data/repositories/terms_repository.dart';
import '../features/auth/data/services/apple_auth_service.dart';
import '../features/auth/data/services/auth_service.dart';
import '../features/auth/data/services/google_auth_service.dart';
import '../features/auth/data/services/kakao_auth_service.dart';
import '../features/auth/data/services/profile_service.dart';
import '../features/auth/data/services/terms_service.dart';
import '../features/bands/data/repositories/band_join_repository.dart';
import '../features/bands/data/repositories/band_profile_repository.dart';
import '../features/bands/data/repositories/band_repository.dart';
import '../features/bands/data/repositories/remote_band_profile_repository.dart';
import '../features/bands/data/services/band_profile_service.dart';
import '../features/bands/data/services/band_service.dart';
import '../features/chat/data/repositories/chat_repository.dart';
import '../features/chat/data/repositories/remote_chat_repository.dart';
import '../features/chat/data/services/chat_service.dart';
import '../features/chat/data/services/stomp_chat_socket.dart';
import '../features/feeds/data/repositories/feed_repository.dart';
import '../features/feeds/data/services/feed_service.dart';
import '../features/lineup/data/repositories/network_lineup_repository.dart';
import '../features/lineup/data/services/lineup_service.dart';
import '../features/lineup/data/repositories/lineup_repository.dart';
import '../features/performances/data/repositories/concert_creation_repository.dart';
import '../features/performances/data/repositories/concert_edit_repository.dart';
import '../features/performances/data/repositories/concert_participants_repository.dart';
import '../features/performances/data/repositories/concert_repository.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';
import '../features/performances/data/repositories/concert_management_repository.dart';
import '../features/performances/data/repositories/host_band_repository.dart';
import '../features/performances/data/repositories/my_band_membership_repository.dart';
import '../features/performances/data/repositories/local_concert_creation_repository.dart';
import '../features/performances/data/repositories/my_concerts_repository.dart';
import '../features/performances/data/services/concert_detail_service.dart';
import '../features/performances/data/services/concert_creation_service.dart';
import '../features/performances/data/services/host_band_service.dart';
import '../features/performances/data/services/my_concerts_service.dart';
import '../features/performances/data/services/concert_edit_service.dart';
import '../features/performances/data/services/concert_management_service.dart';
import '../features/recruitments/data/repositories/dev_mock_recruit_post_repository.dart';
import '../features/recruitments/data/repositories/recruit_favorite_repository.dart';
import '../features/recruitments/data/repositories/recruit_post_list_repository.dart';
import '../features/recruitments/data/repositories/recruit_post_repository.dart';
import '../features/recruitments/data/services/recruit_post_service.dart';
import '../features/notifications/data/repositories/dev_notification_samples.dart';
import '../features/notifications/data/repositories/notification_preferences_repository.dart';
import '../features/notifications/data/repositories/notification_repository.dart';
import '../features/notifications/data/repositories/push_token_repository.dart';
import '../features/notifications/data/services/notification_service.dart';
import '../features/schedules/data/repositories/schedule_repository.dart';
import '../features/schedules/data/services/schedule_service.dart';
import '../features/ticketing/data/repositories/booking_management_repository.dart';
import '../features/entry/data/repositories/live_entry_repository.dart';
import '../features/entry/data/services/live_entry_service.dart';
import '../features/ticketing/data/repositories/live_ticket_page_repository.dart';
import '../features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import '../features/ticketing/data/services/booking_management_service.dart';
import '../features/ticketing/data/services/live_ticket_page_service.dart';
import '../features/ticketing/data/services/live_ticket_sales_service.dart';
import '../features/uploads/data/repositories/upload_repository.dart';
import '../features/uploads/data/services/upload_service.dart';
import 'concert_lineup_session.dart';
import 'dev_mock_concert_session.dart';
import 'env.dart';

/// 앱 공통 객체를 생성·연결한다. 앱 시작 시 한 번만 호출한다.
///
/// - 앱 전체가 공유하는 Service·Repository 등만 등록한다.
/// - ViewModel(Notifier)은 Riverpod이 관리하므로 등록하지 않는다.
/// - 다른 코드는 getIt을 직접 조회하지 않고 연결 Provider를 거친다.
///
/// [pushReady]는 Firebase를 시작했는지다. 아니면 푸시 없이 앱 안 알림만 쓴다.
void setupDi(AppEnv env, {bool pushReady = false}) {
  // dev MOCK_ACCOUNT면 실제 계정을 지우지 않고 탈퇴를 흉내 낸다. 모르는 이름이면 여기서 바로 실패한다.
  final accountScenario = env.usesAccountMock
      ? DevAccountScenario.values.byName(env.accountMock)
      : null;
  getIt
    ..registerSingleton<AppEnv>(env)
    ..registerLazySingleton<PushService>(
      () => pushReady
          ? FirebasePushService(FirebaseMessaging.instance)
          : const UnavailablePushService(),
    )
    ..registerSingleton<FlutterSecureStorage>(const FlutterSecureStorage())
    ..registerSingleton<SharedPreferencesAsync>(SharedPreferencesAsync());
  getIt
    ..registerLazySingleton(() => SecureStore(getIt<FlutterSecureStorage>()))
    ..registerLazySingleton(
      () => SessionExpiry(
        currentGeneration: () => getIt<SecureStore>().sessionGeneration,
      ),
    )
    // API 호출용 Dio. 토큰을 붙이고 만료되면 재발급한다.
    // 재발급·재시도는 인터셉터가 없는 Dio로 보낸다.
    ..registerLazySingleton<Dio>(
      () =>
          createDio(baseUrl: env.apiBaseUrl, sessionStore: getIt<SecureStore>())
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
    ..registerLazySingleton(AppleAuthService.new)
    ..registerLazySingleton(
      () => AuthRepository(
        getIt<AuthService>(),
        getIt<KakaoAuthService>(),
        getIt<GoogleAuthService>(),
        getIt<AppleAuthService>(),
      ),
    )
    ..registerLazySingleton(() => TermsService(getIt<Dio>()))
    ..registerLazySingleton(() => TermsRepository(getIt<TermsService>()))
    ..registerLazySingleton(() => AccountService(getIt<Dio>()))
    ..registerLazySingleton<AccountRepository>(() {
      final remote = RemoteAccountRepository(getIt<AccountService>());
      return accountScenario == null
          ? remote
          : DevMockAccountRepository(accountScenario, remote);
    })
    ..registerLazySingleton(() => ProfileService(getIt<Dio>()))
    ..registerLazySingleton(() => ProfileRepository(getIt<ProfileService>()))
    ..registerLazySingleton(() => BandService(getIt<Dio>()))
    ..registerLazySingleton(() => BandRepository(getIt<BandService>()))
    ..registerLazySingleton(
      () => BandJoinRepository(getIt<BandService>(), getIt<BandRepository>()),
    )
    ..registerLazySingleton(() => PhotoPicker(ImagePicker()))
    ..registerLazySingleton(ImageGallery.new)
    ..registerLazySingleton(ShareSheet.new)
    ..registerLazySingleton(
      () => UploadService(getIt<Dio>(), createStorageDio()),
    )
    ..registerLazySingleton(
      () => UploadRepository(
        getIt<UploadService>(),
        session: getIt<SessionExpiry>(),
      ),
    )
    ..registerLazySingleton(() => ConcertManagementService(getIt<Dio>()))
    ..registerLazySingleton(() => LineupService(getIt<Dio>()))
    ..registerFactory<LineupRepository>(
      () => NetworkLineupRepository(getIt<LineupService>()),
    )
    ..registerFactory(() => ChatService(getIt<Dio>()))
    // 요청 취소 토큰·캐시·소켓은 로그인 세션마다 새로 만들고 함께 폐기한다.
    ..registerFactoryParam<ChatRepository, String?, void>(
      (viewerUserId, _) => RemoteChatRepository(
        viewerUserId: viewerUserId,
        service: getIt<ChatService>(),
        myBands: MyBandMembershipRepository(getIt<HostBandService>()),
        socket: StompChatSocket(url: env.chatSocketUrl),
        readAccessToken: () =>
            getIt<SecureStore>().read(SecureStore.accessTokenKey),
        expiry: getIt<SessionExpiry>(),
      ),
    )
    ..registerLazySingleton<ConcertParticipantsRepository>(
      () => RemoteConcertParticipantsRepository(getIt<ConcertDetailService>()),
    )
    ..registerLazySingleton(() => ConcertDetailService(getIt<Dio>()))
    ..registerLazySingleton<ConcertRepository>(
      () => RemoteConcertRepository(getIt<ConcertDetailService>()),
    )
    ..registerLazySingleton(() => NotificationService(getIt<Dio>()))
    // 로그인 세션마다 새로 만든다 (app/providers.dart). dev 예시 모드는 서버 없이 메모리 목록.
    ..registerFactory<NotificationRepository>(
      () => env.usesNotificationMock
          ? DevNotificationRepository(devNotificationSamples(DateTime.now()))
          : RemoteNotificationRepository(
              getIt<NotificationService>(),
              getIt<SessionExpiry>(),
            ),
    )
    // 서버 설정. dev 예시 모드는 서버 없이 기기에 저장한다.
    ..registerLazySingleton<NotificationPreferencesRepository>(
      () => env.usesNotificationMock
          ? LocalNotificationPreferencesRepository(
              getIt<SharedPreferencesAsync>(),
            )
          : RemoteNotificationPreferencesRepository(
              getIt<NotificationService>(),
              getIt<SessionExpiry>(),
              getIt<SharedPreferencesAsync>(),
            ),
    )
    // iOS·Android만 서버에 토큰을 등록한다. dev 예시 모드는 서버를 부르지 않는다.
    ..registerLazySingleton<PushTokenRepository>(
      () => switch ((env.usesNotificationMock, defaultTargetPlatform)) {
        (false, TargetPlatform.iOS) => RemotePushTokenRepository(
          getIt<NotificationService>(),
          getIt<SessionExpiry>(),
          PushPlatform.ios,
        ),
        (false, TargetPlatform.android) => RemotePushTokenRepository(
          getIt<NotificationService>(),
          getIt<SessionExpiry>(),
          PushPlatform.android,
        ),
        _ => PendingPushTokenRepository(),
      },
    )
    ..registerLazySingleton(() => MyConcertsService(getIt<Dio>()))
    ..registerLazySingleton<MyConcertsRepository>(
      () => RemoteMyConcertsRepository(
        getIt<MyConcertsService>(),
        loadRegionNames: () async {
          final regions = await getIt<RecruitPostListRepository>()
              .fetchRegions();
          return {for (final region in regions) region.code: region.name};
        },
      ),
    )
    ..registerLazySingleton(() => ConcertEditService(getIt<Dio>()))
    ..registerLazySingleton<ConcertEditRepository>(
      () => RemoteConcertEditRepository(getIt<ConcertEditService>()),
    )
    ..registerLazySingleton(() => RecruitPostService(getIt<Dio>()))
    ..registerLazySingleton<RecruitPostRepository>(
      () => RemoteRecruitPostRepository(getIt<RecruitPostService>()),
    )
    ..registerLazySingleton(DevMockRecruitPostIds.new)
    ..registerLazySingleton(() => BookingManagementService(getIt<Dio>()))
    ..registerFactory(
      () => BookingManagementRepository(getIt<BookingManagementService>()),
    )
    ..registerLazySingleton(() => LiveTicketSalesService(getIt<Dio>()))
    ..registerFactory(
      () => LiveTicketSalesRepository(
        getIt<LiveTicketSalesService>(),
        positionLabels: () async {
          final options = await getIt<BandRepository>().fetchOptions();
          return {
            for (final option in options.positions) option.code: option.label,
          };
        },
      ),
    )
    ..registerLazySingleton(() => LiveEntryService(getIt<Dio>()))
    ..registerFactory(() => LiveEntryRepository(getIt<LiveEntryService>()))
    ..registerLazySingleton(() => LiveTicketPageService(getIt<Dio>()))
    ..registerFactory<LiveTicketPageRepository>(
      () => RemoteLiveTicketPageRepository(getIt<LiveTicketPageService>()),
    )
    ..registerLazySingleton(() => ScheduleService(getIt<Dio>()))
    ..registerLazySingleton<ScheduleRepository>(
      () => RemoteScheduleRepository(getIt<ScheduleService>()),
    )
    // 삭제 기록과 명시적 dev 목업의 공연·공고는 로그인 세션 단위로 만든다.
    ..registerFactory<ConcertManagementRepository>(
      () => env.usesConcertMock
          ? DevMockConcertSession(
              DevMockConcertRepository(
                getIt<ConcertRepository>(),
                getIt<ConcertEditRepository>(),
              ),
              getIt<ConcertParticipantsRepository>(),
              getIt<RecruitPostRepository>(),
              getIt<DevMockRecruitPostIds>(),
              lineupService: getIt<LineupService>(),
              managementService: getIt<ConcertManagementService>(),
            )
          : ConcertLineupSession(
              getIt<ConcertRepository>(),
              getIt<ConcertParticipantsRepository>(),
              getIt<LineupService>(),
              getIt<ConcertManagementService>(),
            ),
    )
    ..registerLazySingleton(() => FeedService(getIt<Dio>()))
    ..registerLazySingleton<FeedRepository>(
      () => RemoteFeedRepository(getIt<FeedService>()),
    )
    ..registerLazySingleton<RecruitPostListRepository>(
      () => RemoteRecruitPostListRepository(getIt<RecruitPostService>()),
    )
    ..registerLazySingleton<RecruitFavoriteRepository>(
      () => RemoteRecruitFavoriteRepository(getIt<RecruitPostService>()),
    )
    ..registerLazySingleton(() => HostBandService(getIt<Dio>()))
    ..registerLazySingleton(
      () => RemoteHostBandRepository(getIt<HostBandService>()),
    )
    ..registerLazySingleton<HostBandRepository>(
      () => env.usesConcertMock
          ? const FakeHostBandRepository()
          : getIt<RemoteHostBandRepository>(),
    )
    ..registerLazySingleton(() => ConcertCreationService(getIt<Dio>()))
    ..registerLazySingleton(LocalConcertCreationRepository.new)
    ..registerLazySingleton(
      () => env.usesConcertMock
          ? ConcertCreationRepository(
              local: getIt<LocalConcertCreationRepository>(),
            )
          : ConcertCreationRepository.remote(
              getIt<ConcertCreationService>(),
              getIt<RemoteHostBandRepository>(),
            ),
    )
    // 밴드 프로필·내 밴드 목록 (docs/api/band-profile.md). 코드 표시 이름은 BandRepository의 선택지를 같이 쓴다.
    ..registerLazySingleton(() => BandProfileService(getIt<Dio>()))
    ..registerLazySingleton<BandProfileRepository>(
      () => RemoteBandProfileRepository(
        getIt<BandProfileService>(),
        getIt<BandRepository>(),
      ),
    )
    ..registerLazySingleton(LinkOpener.new);
}

/// 재설치 후 첫 실행이면 키체인에 남은 세션을 지운다. `setupDi` 다음, 화면을 띄우기 전에 부른다.
Future<void> clearSessionIfReinstalled() => getIt<SessionRepository>()
    .clearIfReinstalled(getIt<SharedPreferencesAsync>());

/// 인증과 동일한 보안 저장소를 사용한다. 분석 시작 실패는 앱 시작을 막지 않는다.
Future<Analytics> startAnalytics(AppEnv env) async {
  if (env.mixpanelToken.isEmpty) return const NoopAnalytics();
  try {
    return await MixpanelAnalytics.init(
      env.mixpanelToken,
      getIt<SharedPreferencesAsync>(),
      getIt<SecureStore>(),
    );
  } catch (error) {
    if (kDebugMode) debugPrint('[Analytics] 시작 실패: ${error.runtimeType}');
    return const NoopAnalytics();
  }
}
