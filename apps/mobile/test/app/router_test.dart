import 'dart:async';

import 'package:flutter/material.dart' show Dialog, MaterialPageRoute;
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:kakao_map_sdk/kakao_map_sdk.dart' show ChannelType;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/main_shell.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/models/withdrawal_check.dart';
import 'package:highfive/features/account/presentation/providers/account_providers.dart';
import 'package:highfive/features/account/presentation/views/withdrawal_row.dart';
import 'package:highfive/features/auth/data/repositories/auth_repository.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:dio/dio.dart';
import 'package:highfive/features/auth/data/dto/login_response_dto.dart';
import 'package:highfive/features/auth/data/services/apple_auth_service.dart';
import 'package:highfive/features/auth/data/services/auth_service.dart';
import 'package:highfive/features/auth/data/services/google_auth_service.dart';
import 'package:highfive/features/auth/data/services/kakao_auth_service.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/models/social_provider.dart';
import 'package:highfive/features/auth/presentation/providers/auth_providers.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/auth/presentation/views/login_view.dart';
import 'package:highfive/features/auth/presentation/views/profile_info_view.dart';
import 'package:highfive/features/auth/presentation/view_models/profile_view_model.dart';
import 'package:highfive/features/auth/data/repositories/profile_repository.dart';
import 'package:highfive/features/auth/data/services/profile_service.dart';
import 'package:highfive/features/auth/models/nickname_check_result.dart';
import 'package:highfive/features/auth/models/profile_draft.dart';
import 'package:highfive/features/auth/models/profile_options.dart';
import 'package:highfive/features/auth/presentation/providers/profile_providers.dart';
import 'package:highfive/features/auth/presentation/views/profile_photo_view.dart';
import 'package:highfive/features/auth/presentation/views/terms_agreement_sheet.dart';
import 'package:highfive/features/auth/presentation/widgets/my_profile_section.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_draft.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/created_band.dart';
import 'package:highfive/features/bands/models/band_preview.dart';
import 'package:highfive/features/bands/models/joined_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_basics_view.dart';
import 'package:highfive/features/bands/presentation/views/band_details_view.dart';
import 'package:highfive/features/bands/presentation/views/band_invite_view.dart';
import 'package:highfive/features/bands/presentation/views/band_photo_view.dart';
import 'package:highfive/features/bands/presentation/views/band_profile_view.dart';
import 'package:highfive/features/bands/presentation/views/band_start_view.dart';
import 'package:highfive/features/home/presentation/providers/home_providers.dart';
import 'package:highfive/features/bands/presentation/widgets/band_invite_sheet.dart';
import 'package:highfive/features/bands/presentation/widgets/band_joined_dialog.dart';
import 'package:highfive/features/home/presentation/views/home_view.dart';
import 'package:highfive/features/home/presentation/widgets/home_recruiting_section.dart';
import 'package:highfive/features/home/presentation/widgets/live_home_concert_card.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/lineup/data/repositories/fake_lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/lineup/presentation/views/setlist_view.dart';
import 'package:highfive/features/lineup/presentation/widgets/setlist_band_card.dart';
import 'package:highfive/features/my_page/presentation/views/my_page_view.dart';
import 'package:highfive/features/bands/presentation/widgets/my_bands_section.dart';
import 'package:highfive/features/my_page/presentation/views/settings_view.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_my_concerts_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_edit_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/presentation/views/concert_edit_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_band_profile_view.dart';
import 'package:highfive/features/performances/presentation/views/my_concerts_section.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/presentation/view_models/concert_management_view_model.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/shared/widgets/show/show_confirm_popup.dart';
import 'package:highfive/shared/widgets/show/show_progress_card.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_page_header.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_info_tab.dart';
import 'package:highfive/features/performances/presentation/widgets/recruit_post_load_sheet.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_text_field.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_progress_bar.dart';
import 'package:highfive/features/performances/data/repositories/host_band_repository.dart';
import 'package:highfive/features/performances/data/services/host_band_service.dart';
import 'package:highfive/features/performances/data/services/concert_creation_service.dart';
import 'package:highfive/features/performances/data/repositories/concert_creation_repository.dart';
import 'package:highfive/features/performances/data/repositories/local_concert_creation_repository.dart';
import 'package:highfive/features/performances/models/concert_draft.dart';
import 'package:highfive/features/performances/data/dto/kakao_venue_page_dto.dart';
import 'package:highfive/features/performances/data/services/kakao_venue_search.dart';
import 'package:highfive/features/performances/models/concert_genre.dart';
import 'package:highfive/features/performances/presentation/providers/concert_creation_providers.dart';
import 'package:highfive/features/performances/presentation/providers/kakao_venue_search_provider.dart';
import 'package:highfive/features/performances/presentation/views/concert_venue_confirmation_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_creation_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_venue_search_view.dart';
import 'package:highfive/features/performances/presentation/widgets/host_band_picker_sheet.dart';
import 'package:highfive/features/performances/presentation/widgets/perform_date_sheet.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_favorite_list_body.dart';
import 'package:highfive/features/recruitments/presentation/views/recruitment_list_view.dart';
import 'package:highfive/shared/widgets/app_bottom_nav_bar.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/app_chip.dart';

import '../support/capture.dart';
import '../features/chat/data/chat_api_stub.dart';
import '../features/recruitments/fake_recruit_favorite_repository.dart';
import '../features/recruitments/fake_recruit_post_list_repository.dart';
import '../helpers/fake_public_ticket_page_repository.dart';
import '../helpers/concert_delete_repository.dart';
import '../helpers/recruit_post_detail_sample.dart';

import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_create_view.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_detail_view.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_search_view.dart';

const _session = Session(accessToken: 'a');

class _VenueSearch extends KakaoVenueSearchService {
  _VenueSearch(super.javascriptAppKey);

  @override
  Future<KakaoVenuePageDto> search(String query, int page) async =>
      KakaoVenuePageDto({
        'status': 'OK',
        'items': [
          for (var index = 1; index <= 15; index++)
            {
              'place_name': query,
              'address_name': '서울 마포구 $index',
              'x': '126.9201',
              'y': '37.5484',
            },
        ],
        'hasNext': false,
        'totalCount': 15,
      });
}

/// 주최 밴드 목록을 비운 횟수를 센다.
class _CountingHostBands extends RemoteHostBandRepository {
  _CountingHostBands() : super(HostBandService(Dio()));

  int clears = 0;

  @override
  void clearSession() {
    clears++;
    super.clearSession();
  }
}

/// 탈퇴 API 대신 바로 성공한다. 확인 결과는 [check] (기본: 대표자인 밴드 없음).
/// 저장된 개인 프로필(사진 있음)을 돌려주고 저장 요청을 기록한다.
/// 저장하면 그 값을 저장된 프로필로 돌려준다. 저장 응답은 [nextStep]
/// (온보딩은 밴드 시작, 밴드가 있는 회원의 마이페이지 수정은 홈).
class _FakeProfileRepository extends ProfileRepository {
  _FakeProfileRepository({this.nextStep = NextStep.bandStart})
    : super(ProfileService(Dio()));

  static const savedImageUrl = 'https://cdn.test/users/12/profile/old.jpg';

  final NextStep nextStep;
  final saved = <ProfileDraft>[];

  @override
  Future<ProfileOptions> fetchOptions() async => (
    genres: [(code: 'ROCK', label: '록')],
    positions: [(code: 'VOCAL', label: '보컬')],
  );

  @override
  Future<ProfileDraft?> fetchSavedProfile() async =>
      saved.lastOrNull ??
      const ProfileDraft(
        nickname: '두현',
        genreCodes: ['ROCK'],
        positionCodes: ['VOCAL'],
        profileImageUrl: savedImageUrl,
      );

  @override
  Future<NicknameCheckResult> checkNickname(String nickname) async =>
      NicknameCheckResult.available;

  @override
  Future<NextStep> saveProfile(ProfileDraft draft) async {
    saved.add(draft);
    return nextStep;
  }
}

class _FakeAccountRepository implements AccountRepository {
  _FakeAccountRepository([this.check = const WithdrawalCheck()]);

  final WithdrawalCheck check;
  int withdrawCalls = 0;

  @override
  Future<WithdrawalCheck> checkWithdrawal() async => check;

  @override
  Future<void> withdraw() async => withdrawCalls++;
}

class _FailNextStepOnce extends SecureStore {
  _FailNextStepOnce() : super(const FlutterSecureStorage());

  int writes = 0;

  @override
  Future<void> write(String key, String value) async {
    if (key == SecureStore.nextStepKey && ++writes == 1) {
      throw StateError('fixture');
    }
    await super.write(key, value);
  }
}

class _FailingTokenWrite extends SecureStore {
  _FailingTokenWrite() : super(const FlutterSecureStorage());

  @override
  Future<void> write(String key, String value) async {
    if (key == SecureStore.accessTokenKey) throw StateError('fixture');
    await super.write(key, value);
  }
}

final _concerts = FakeConcertRepository(
  concerts: FakeMyConcertsRepository.samples,
);

final _sampleIds = FakeMyConcertsRepository.samples
    .map((concert) => concert.concertId)
    .toList();

class _UnpublishedTickets extends Fake implements LiveTicketPageRepository {
  @override
  Future<LiveTicketPage?> fetch(int concertId) async => null;
}

class _CreatedConcertDetails extends FakeConcertEditRepository {
  _CreatedConcertDetails(ConcertDetail concert) : super(concerts: [concert]);

  bool accessLost = false;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    final detail = await super.fetchDetail(concertId);
    // 실제 GET처럼 내용이 같아도 매번 새 객체를 돌려준다.
    return accessLost ? detail.copyWith(myBandIds: []) : detail.copyWith();
  }
}

/// 완료 순서만 제어하고 실제 삭제·권한·세션 처리는 세션 저장소에 맡긴다.
class _HeldDeletionRepository extends TestConcertDeleteRepository {
  _HeldDeletionRepository(super.details, super.participants, this.release);

  final Completer<void> release;

  @override
  Future<void> deleteConcert(int concertId) async {
    await release.future;
    await super.deleteConcert(concertId);
  }
}

/// 상세의 참여 밴드와 같은 ID를 셋리스트 조회에도 제공한다.
class _ParticipantSetlists extends FakeLineupRepository {
  @override
  bool supportsEditing(int concertId, {int? bandId}) {
    final teams = FakeMyConcertsRepository.participantSamples[concertId];
    return teams != null &&
        (bandId == null || teams.any((team) => team.bandId == bandId));
  }

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) async {
    final team = FakeMyConcertsRepository.participantSamples[concertId]!
        .singleWhere((team) => team.bandId == bandId);
    return BandSetlist(
      isHost: team.isHost,
      canEdit: false,
      band: LineupBand(
        bandId: team.bandId,
        name: team.name,
        genres: team.genres,
        memberCount: team.memberCount ?? 4,
      ),
      songs: const [],
    );
  }
}

/// 서버 대신 바로 로그인 응답을 돌려준다.
/// 서버 대신 어떤 코드든 합류시킨다.
class _FakeBandJoinRepository implements BandJoinRepository {
  int joins = 0;
  @override
  Future<BandPreview> preview(String inviteCode) async => (
    id: 1,
    name: '소음공장',
    profileImageUrl: null,
    leaderNickname: null,
    genres: const <String>[],
    careerLevel: null,
    introduction: '',
  );

  @override
  Future<JoinedBand> join(String inviteCode) async {
    joins++;
    return (id: 1, name: '소음공장');
  }
}

class _AlreadyJoined extends _FakeBandJoinRepository {
  @override
  Future<BandPreview> preview(String inviteCode) async =>
      throw const BandFailure(BandFailureReason.alreadyMember);
}

class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(Dio());

  @override
  Future<LoginResponseDto> login(
    String provider, {
    required String providerToken,
    String? authorizationCode,
  }) async => const LoginResponseDto(
    accessToken: 'a',
    refreshToken: 'r',
    user: LoginUserDto(id: 1, status: 'ACTIVE'),
    nextStep: 'HOME',
  );

  @override
  Future<void> logout() async {}
}

/// 카카오 SDK 대신 바로 토큰을 돌려준다.
class _FakeKakaoAuthService extends KakaoAuthService {
  @override
  Future<String?> login() async => 'kakao-token';
}

/// Google SDK 대신 바로 토큰을 돌려준다.
class _FakeGoogleAuthService extends GoogleAuthService {
  _FakeGoogleAuthService() : super(iosClientId: '', serverClientId: '');

  @override
  Future<String?> login() async => 'google-token';
}

/// 서버 대신 선택지와 생성 결과를 돌려준다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  final created = <BandDraft>[];

  @override
  Future<BandOptions> fetchOptions() async => (
    genres: [(code: 'ROCK', label: '록')],
    positions: [(code: 'VOCAL', label: '보컬')],
    careerLevels: [(code: 'Y1_TO_3', label: '1~3년')],
    regions: [(code: 'SEOUL', label: '서울')],
  );

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) async => [
    (code: '11440', label: '마포구'),
  ];

  @override
  Future<CreatedBand> createBand(BandDraft draft) async {
    created.add(draft);
    return (id: 12, name: draft.name, inviteCode: 'K7QX');
  }
}

/// [stored]가 저장된 상태로 앱을 처음부터 띄운다 (앱 재시작과 같다).
/// 공고 상세만 돌려주는 저장소. 홈 카드 → 상세 이동을 확인한다.
class _RecruitPostDetails implements RecruitPostRepository {
  final fetched = <int>[];
  final submissions = <int>[];

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) async {
    fetched.add(recruitPostId);
    return recruitPostDetailSample(recruitPostId: recruitPostId);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) {
    submissions.add(concertId);
    throw UnimplementedError();
  }

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> close(int recruitPostId) => throw UnimplementedError();

  @override
  Future<void> delete(int recruitPostId) => throw UnimplementedError();
}

const _prodEnv = AppEnv(
  flavor: Flavor.prod,
  apiBaseUrl: 'http://localhost',
  kakaoNativeAppKey: 'test',
  googleIosClientId: 'test',
  googleServerClientId: 'test',
);

Future<void> _start(
  WidgetTester tester,
  Map<String, String> stored, {
  LocalConcertCreationRepository? local,
  HostBandRepository? hostBands,
  ConcertCreationRepository? creation,
  ConcertRepository? concerts,
  List<int> myConcertIds = const [],
  LiveTicketPageRepository tickets = const FakePublicTicketPageRepository(),
  Completer<void>? deletion,
  FakeLineupRepository? lineup,
  BandRepository? bands,
  BandJoinRepository? invite,
  SecureStore? store,
  AccountRepository? account,
  ProfileRepository? profile,
  List<RecruitPostSummary> recruiting = const [],
  FakeRecruitPostListRepository? homePosts,
  RecruitPostRepository? recruitPosts,
  KakaoVenueSearchService Function(String)? venueSearch,
  List<RecruitRegion> regions = const [],
  AppEnv env = _prodEnv,
}) async {
  usePhoneSize(tester);
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  FlutterSecureStorage.setMockInitialValues(Map.of(stored));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        liveTicketPageRepositoryProvider.overrideWithValue(tickets),
        if (venueSearch != null)
          kakaoVenueSearchFactoryProvider.overrideWithValue(venueSearch),
        sessionConcertRepositoryProvider.overrideWith((ref) {
          ref.watch(
            sessionProvider.select((state) => state.value?.accessToken),
          );
          final details = ref.watch(concertRepositoryProvider);
          final participants = ref.watch(concertParticipantsRepositoryProvider);
          final repository = deletion == null
              ? FakeConcertManagementRepository(details, participants)
              : _HeldDeletionRepository(details, participants, deletion);
          ref.listen(
            sessionProvider.select((state) => state.value?.accessToken),
            (previous, next) {
              if (previous != next) repository.endSession();
            },
          );
          ref.onDispose(repository.endSession);
          return repository;
        }),
        appEnvProvider.overrideWithValue(env),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
        bandSessionExpiryProvider.overrideWith(
          (ref) => ref.read(sessionExpiryProvider),
        ),
        sessionRepositoryProvider.overrideWithValue(
          SessionRepository(store ?? SecureStore(const FlutterSecureStorage())),
        ),
        lineupRepositoryProvider.overrideWith(
          (_) =>
              lineup ??
              FakeLineupRepository(concertIds: [1, 2, ...myConcertIds]),
        ),
        authRepositoryProvider.overrideWithValue(
          AuthRepository(
            _FakeAuthService(),
            _FakeKakaoAuthService(),
            _FakeGoogleAuthService(),
            AppleAuthService(),
          ),
        ),
        concertRepositoryProvider.overrideWithValue(concerts ?? _concerts),
        if (concerts is FakeConcertEditRepository) ...[
          concertEditRepositoryProvider.overrideWithValue(concerts),
          recruitPostConcertRepositoryProvider.overrideWithValue(concerts),
        ],
        concertParticipantsRepositoryProvider.overrideWithValue(
          FakeConcertParticipantsRepository(
            participants: FakeMyConcertsRepository.participantSamples,
          ),
        ),
        myConcertsRepositoryProvider.overrideWith(
          (ref) => FakeMyConcertsRepository(
            // 루트 override는 자동 scope되지 않는다. 상세 scope에 주입하는
            // 동일한 세션 저장소를 직접 구독해 숨김 기록과 세션 수명을 공유한다.
            ref.watch(sessionConcertRepositoryProvider),
            clock: ref.watch(myConcertsClockProvider),
            concertIds: myConcertIds,
          ),
        ),
        myConcertsClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 11, 28, 3),
        ),
        hostBandRepositoryProvider.overrideWithValue(
          hostBands ?? const FakeHostBandRepository(),
        ),
        concertCreationRepositoryProvider.overrideWithValue(
          creation ?? ConcertCreationRepository(local: local),
        ),
        concertTodayProvider.overrideWithValue(() => DateTime(2026, 11, 28)),
        bandRepositoryProvider.overrideWithValue(
          bands ?? _FakeBandRepository(),
        ),
        // 팀 모집 탭이 공고 목록을 바로 읽는다. 네트워크 없는 저장소로 바꿔 끼운다.
        recruitPostListRepositoryProvider.overrideWithValue(
          FakeRecruitPostListRepository(regions: regions),
        ),
        accountRepositoryProvider.overrideWithValue(
          account ?? _FakeAccountRepository(),
        ),
        // 위임하러 가기·내 밴드가 여는 밴드 프로필. 네트워크 없는 예시 밴드.
        bandProfileRepositoryProvider.overrideWithValue(
          FakeBandProfileRepository(),
        ),
        // 홈 `지금 팀을 모집 중인 공연`도 같은 목록을 읽는다.
        homeRecruitPostRepositoryProvider.overrideWithValue(
          homePosts ?? FakeRecruitPostListRepository(posts: recruiting),
        ),
        // 홈 카드가 여는 공고 상세.
        if (recruitPosts != null)
          recruitPostRepositoryProvider.overrideWithValue(recruitPosts),
        // 마이페이지 저장한 공고 탭. 네트워크 없는 메모리 예시.
        recruitFavoriteRepositoryProvider.overrideWithValue(
          FakeRecruitFavoriteRepository(),
        ),
        bandJoinRepositoryProvider.overrideWithValue(
          invite ?? _FakeBandJoinRepository(),
        ),
        if (profile != null)
          profileRepositoryProvider.overrideWithValue(profile),
      ],
      child: capturable(const HighfiveApp()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillConcert(WidgetTester tester, String title) async {
  await tester.enterText(find.byKey(ConcertCreationView.titleKey), title);
  await tester.tap(find.byType(AppChip).first);
  await tester.tap(find.byKey(ConcertCreationView.performDateKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(PerformDateSheet.dayKey(DateTime(2026, 11, 30))));
  await tester.pump();
  await tester.tap(find.byKey(PerformDateSheet.confirmKey));
  await tester.pumpAndSettle();
}

Future<void> _submitConcert(WidgetTester tester, String title) async {
  await _fillConcert(tester, title);
  await tester.tap(find.byKey(ConcertCreationView.submitKey));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadCaptureFonts);
  group('sessionRedirect', () {
    test('세션을 읽는 중이면 스플래시로 보낸다', () {
      const loading = AsyncLoading<Session?>();
      expect(sessionRedirect(loading, AppRoutes.home), AppRoutes.splash);
      expect(sessionRedirect(loading, AppRoutes.splash), isNull);
    });

    test('로그인 안 됐으면 로그인 전 화면만 허용하고 나머지는 로그인으로 보낸다', () {
      const signedOut = AsyncData<Session?>(null);
      expect(sessionRedirect(signedOut, AppRoutes.splash), AppRoutes.login);
      expect(sessionRedirect(signedOut, AppRoutes.home), AppRoutes.login);
      expect(sessionRedirect(signedOut, AppRoutes.login), isNull);
      expect(sessionRedirect(signedOut, AppRoutes.signup), isNull);
    });

    test('dev 위젯 모음은 세션 상태와 상관없이 그대로 둔다', () {
      const states = <AsyncValue<Session?>>[
        AsyncLoading(),
        AsyncData(null),
        AsyncData(_session),
      ];
      for (final state in states) {
        expect(sessionRedirect(state, AppRoutes.devWidgets), isNull);
      }
    });

    test('세션 복원에 실패하면 로그인 안 된 것으로 본다', () {
      final failed = AsyncError<Session?>(Exception('read'), StackTrace.empty);
      expect(sessionRedirect(failed, AppRoutes.splash), AppRoutes.login);
    });

    test('로그인 됐으면 스플래시·로그인 전 화면에서 홈으로 보내고 나머지는 그대로 둔다', () {
      const signedIn = AsyncData<Session?>(_session);
      expect(sessionRedirect(signedIn, AppRoutes.splash), AppRoutes.home);
      expect(sessionRedirect(signedIn, AppRoutes.login), AppRoutes.home);
      expect(sessionRedirect(signedIn, AppRoutes.recruit), isNull);
      expect(
        sessionRedirect(signedIn, AppRoutes.termsDetailOf(1)),
        AppRoutes.home,
      );
    });

    test('프로필을 만들기 전이면 프로필 정보·사진 화면만 허용하고 나머지는 프로필 정보로 보낸다', () {
      const needsProfile = AsyncData<Session?>(
        Session(accessToken: 'a', nextStep: NextStep.profile),
      );
      expect(
        sessionRedirect(needsProfile, AppRoutes.onboardingProfile),
        isNull,
      );
      expect(
        sessionRedirect(needsProfile, AppRoutes.onboardingProfilePhoto),
        isNull,
      );
      for (final location in [
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.home,
        AppRoutes.termsDetailOf(1),
      ]) {
        expect(
          sessionRedirect(needsProfile, location),
          AppRoutes.onboardingProfile,
          reason: location,
        );
      }
    });

    test('밴드가 없으면(밴드 시작) 밴드 시작·새 밴드·프로필 고치기 화면만 허용하고 나머지는 밴드 시작으로 보낸다', () {
      const needsBand = AsyncData<Session?>(
        Session(accessToken: 'a', nextStep: NextStep.bandStart),
      );
      for (final location in [
        AppRoutes.onboardingBand,
        AppRoutes.onboardingBandNew,
        AppRoutes.onboardingBandNewDetails,
        AppRoutes.onboardingBandNewPhoto,
        AppRoutes.onboardingProfile,
        AppRoutes.onboardingProfilePhoto,
      ]) {
        expect(sessionRedirect(needsBand, location), isNull, reason: location);
      }
      for (final location in [
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.home,
        AppRoutes.termsDetailOf(1),
      ]) {
        expect(
          sessionRedirect(needsBand, location),
          AppRoutes.onboardingBand,
          reason: location,
        );
      }
    });

    test('밴드가 생긴 뒤(홈)에는 프로필·밴드 시작 화면에서 홈으로 보낸다', () {
      const done = AsyncData<Session?>(
        Session(accessToken: 'a', nextStep: NextStep.home),
      );
      for (final location in [
        AppRoutes.onboardingProfile,
        AppRoutes.onboardingProfilePhoto,
        AppRoutes.onboardingBand,
        AppRoutes.onboardingBandNew,
        AppRoutes.onboardingBandNewDetails,
        AppRoutes.onboardingBandNewPhoto,
      ]) {
        expect(
          sessionRedirect(done, location),
          AppRoutes.home,
          reason: location,
        );
      }
    });

    test('밴드가 있는 사용자도 마이페이지의 밴드 시작 화면들은 열 수 있다', () {
      const done = AsyncData<Session?>(
        Session(accessToken: 'a', nextStep: NextStep.home),
      );
      for (final location in [
        AppRoutes.myBandStart,
        AppRoutes.myBandNew,
        AppRoutes.myBandNewDetails,
        AppRoutes.myBandNewPhoto,
      ]) {
        expect(sessionRedirect(done, location), isNull, reason: location);
      }
    });

    test('약관 동의 전이면 로그인 화면과 약관 상세만 허용하고 나머지는 로그인으로 보낸다', () {
      const needsTerms = AsyncData<Session?>(
        Session(accessToken: 'a', nextStep: NextStep.terms),
      );
      expect(sessionRedirect(needsTerms, AppRoutes.login), isNull);
      expect(sessionRedirect(needsTerms, AppRoutes.termsDetailOf(1)), isNull);
      expect(sessionRedirect(needsTerms, AppRoutes.home), AppRoutes.login);
      expect(sessionRedirect(needsTerms, AppRoutes.splash), AppRoutes.login);
    });

    test('로그인 안 됐으면 약관 상세도 로그인으로 보낸다', () {
      const signedOut = AsyncData<Session?>(null);
      expect(
        sessionRedirect(signedOut, AppRoutes.termsDetailOf(1)),
        AppRoutes.login,
      );
    });
  });

  Future<void> completeFirstProfile(WidgetTester tester) async {
    expect(find.byType(ProfileInfoView), findsOneWidget);
    await tester.enterText(find.byKey(ProfileInfoView.nicknameFieldKey), '새벽');
    await tester.pump(ProfileViewModel.nicknameValidationDelay);
    await tester.tap(find.byKey(ProfileInfoView.checkButtonKey));
    await tester.tap(find.text('록'));
    await tester.ensureVisible(find.text('보컬'));
    await tester.tap(find.text('보컬'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ProfileInfoView.nextButtonKey));
    await tester.tap(find.byKey(ProfileInfoView.nextButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ProfilePhotoView.submitButtonKey));
    await tester.pumpAndSettle();
  }

  group('밴드 초대 링크', () {
    Future<void> open(WidgetTester tester, String link) async {
      await tester.binding.handlePushRoute(link);
      await tester.pumpAndSettle();
    }

    ProviderContainer scope(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(HighfiveApp)));

    testWidgets('앱을 열면서 받은 초대를 복원하고 취소하면 밴드 시작으로 돌아간다', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue =
          'https://dev-ticket.highfive-app.link/invite/4z4f';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await _start(tester, {
        SecureStore.accessTokenKey: 'a',
        SecureStore.nextStepKey: NextStep.bandStart.name,
      });
      expect(
        tester.widget<BandInviteView>(find.byType(BandInviteView)).code,
        '4Z4F',
      );
      await tester.tap(find.byKey(BandInviteView.cancelButtonKey));
      await tester.pumpAndSettle();
      expect(find.byType(BandStartView), findsOneWidget);
    });

    testWidgets('서버가 가입을 확인하면 과거 밴드 시작 상태를 갱신하고 홈으로 돌아간다', (tester) async {
      final repository = _AlreadyJoined();
      await _start(tester, {
        SecureStore.accessTokenKey: 'a',
        SecureStore.nextStepKey: NextStep.bandStart.name,
      }, invite: repository);
      await open(tester, 'highfive://app/invite/4Z4F');
      await tester.tap(find.byKey(BandInviteView.cancelButtonKey));
      await tester.pumpAndSettle();
      expect(repository.joins, 0);
      expect(find.byType(HomeView), findsOneWidget);
      expect(
        scope(tester).read(sessionProvider).value?.nextStep,
        NextStep.home,
      );
    });

    testWidgets('가입 후 저장이 실패하면 가입 요청 없이 세션 저장만 재시도한다', (tester) async {
      final store = _FailNextStepOnce();
      final repository = _FakeBandJoinRepository();
      await _start(
        tester,
        {
          SecureStore.accessTokenKey: 'a',
          SecureStore.nextStepKey: NextStep.bandStart.name,
        },
        store: store,
        invite: repository,
      );
      await open(tester, 'highfive://app/invite/4Z4F');
      await tester.tap(find.byKey(BandInviteView.joinButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(BandInviteView.retryButtonKey));
      await tester.pumpAndSettle();
      expect(repository.joins, 1);
      expect(store.writes, 2);
      expect(find.byType(BandProfileView), findsOneWidget);
    });

    testWidgets('이미 로그인한 회원은 공유 링크를 열고 확인 후 밴드 프로필로 이동한다', (tester) async {
      await _start(tester, {SecureStore.accessTokenKey: 'a'});
      final link = ProviderScope.containerOf(
        tester.element(find.byType(HomeView)),
      ).read(bandInviteUriProvider)('4z4f');
      expect(link, isNotNull);
      await open(tester, link.toString());
      expect(find.byType(BandInviteView), findsOneWidget);
      await tester.tap(find.byKey(BandInviteView.joinButtonKey));
      await tester.pumpAndSettle();
      expect(
        scope(tester).read(routerProvider).state.uri.path,
        AppRoutes.bandOf('1'),
      );
      expect(find.byType(BandProfileView), findsOneWidget);
    });

    testWidgets('웹에서 앱을 열면 로그인과 프로필 작성을 마칠 때까지 초대를 유지한다', (tester) async {
      await _start(tester, {}, profile: _FakeProfileRepository());
      await open(tester, 'highfive://app/invite/4Z4F');
      expect(find.byType(LoginView), findsOneWidget);
      final session = scope(tester).read(sessionProvider.notifier);
      await session.signIn(
        const Session(accessToken: 'a', nextStep: NextStep.profile),
      );
      await tester.pumpAndSettle();
      await completeFirstProfile(tester);
      expect(find.byType(BandInviteView), findsOneWidget);
      await tester.tap(find.byKey(BandInviteView.joinButtonKey));
      await tester.pumpAndSettle();
      expect(
        scope(tester).read(sessionProvider).value?.nextStep,
        NextStep.home,
      );
      expect(find.byType(BandProfileView), findsOneWidget);
    });

    testWidgets('로그인 전에 여러 초대를 받으면 마지막 초대만 열고 취소 후 다시 열지 않는다', (tester) async {
      await _start(tester, {});
      await open(tester, 'highfive://app/invite/A123');
      await open(tester, 'https://dev-ticket.highfive-app.link/invite/B456');
      final container = scope(tester);
      await container
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'a'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<BandInviteView>(find.byType(BandInviteView)).code,
        'B456',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      container.read(routerProvider).refresh();
      await tester.pumpAndSettle();
      expect(find.byType(HomeView), findsOneWidget);
    });

    testWidgets('로그아웃하면 다음 계정에 확인 중인 초대를 넘기지 않는다', (tester) async {
      await _start(tester, {SecureStore.accessTokenKey: 'a'});
      await open(tester, 'highfive://app/invite/4Z4F');
      expect(find.byType(BandInviteView), findsOneWidget);
      final session = scope(tester).read(sessionProvider.notifier);
      await session.signOut();
      await tester.pumpAndSettle();
      await session.signIn(const Session(accessToken: 'b'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeView), findsOneWidget);
    });

    testWidgets('허용되지 않은 주소나 잘못된 코드는 합류 화면을 열지 않는다', (tester) async {
      await _start(tester, {SecureStore.accessTokenKey: 'a'});
      for (final address in [
        'https://bad.test/invite/ABCD',
        'highfive://app/invite/12345',
      ]) {
        await open(tester, address);
        expect(find.byType(HomeView), findsOneWidget);
      }
    });
  });

  testWidgets('저장된 세션이 있으면 앱을 다시 켰을 때 홈으로 간다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});

    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('프로필 정보에서 이전 → 그만두기면 로그아웃해 로그인 화면이고, 다시 켜도 로그인이다', (
    tester,
  ) async {
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.profile.name,
    });
    expect(find.byType(ProfileInfoView), findsOneWidget);

    await tester.tap(find.byKey(ProfileInfoView.leaveButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, '그만두기'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginView), findsOneWidget);

    final stored = await const FlutterSecureStorage().readAll();
    expect(stored, isNot(contains(SecureStore.accessTokenKey)));
    await tester.pumpWidget(const SizedBox());
    await _start(tester, stored);
    expect(find.byType(LoginView), findsOneWidget);
  });

  testWidgets('밴드 시작에서 이전을 누르면 저장된 프로필로 채운 화면이 열리고, 다시 저장하면 밴드 시작이다', (
    tester,
  ) async {
    final profile = _FakeProfileRepository();
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.bandStart.name,
    }, profile: profile);
    expect(find.byType(BandStartView), findsOneWidget);

    await tester.tap(find.byKey(BandStartView.backButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileInfoView), findsOneWidget);
    expect(find.byKey(ProfileInfoView.greetingKey), findsOneWidget);
    expect(find.text('두현'), findsOneWidget);

    await tester.ensureVisible(find.byKey(ProfileInfoView.nextButtonKey));
    await tester.tap(find.byKey(ProfileInfoView.nextButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePhotoView), findsOneWidget);
    // 새로 고르지 않아도 저장된 사진이 있어 건너뛰기가 아니다.
    expect(
      tester
          .widget<AppButton>(find.byKey(ProfilePhotoView.submitButtonKey))
          .label,
      '다음',
    );

    await tester.tap(find.byKey(ProfilePhotoView.submitButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(BandStartView), findsOneWidget);
    expect(find.byType(ProfileInfoView), findsNothing);
    expect(
      profile.saved.single.profileImageUrl,
      _FakeProfileRepository.savedImageUrl,
    );
  });

  testWidgets('밴드 시작에서 연 프로필 정보는 시스템 뒤로 가기로 밴드 시작에 돌아온다', (tester) async {
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.bandStart.name,
    }, profile: _FakeProfileRepository());
    await tester.tap(find.byKey(BandStartView.backButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileInfoView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(BandStartView), findsOneWidget);
    expect(find.byType(ProfileInfoView), findsNothing);
  });

  testWidgets('처음 프로필을 저장하면 사진 화면에서 밴드 시작으로 간다', (tester) async {
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.profile.name,
    }, profile: _FakeProfileRepository());
    await completeFirstProfile(tester);

    expect(find.byType(BandStartView), findsOneWidget);
    expect(find.byType(ProfilePhotoView), findsNothing);
  });

  testWidgets('밴드가 없으면 밴드 시작으로 가고, 새 밴드를 만들어 방 코드 팝업을 닫으면 홈이다', (tester) async {
    final bands = _FakeBandRepository();
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.bandStart.name,
    }, bands: bands);
    expect(find.byType(BandStartView), findsOneWidget);

    await tester.tap(find.byKey(BandStartView.createCardKey));
    await tester.pump();
    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(BandBasicsView.nameFieldKey), '새벽 세시');
    await tester.pump();
    await tester.tap(find.text('록'));
    // 휴대폰 크기에서는 아래 항목이 화면 밖에 있어 스크롤해 누른다.
    await tester.ensureVisible(find.text('1~3년'));
    await tester.tap(find.text('1~3년'));
    await tester.pump();
    await tester.tap(find.byKey(BandBasicsView.nextButtonKey));
    await tester.pumpAndSettle();

    await tester.tap(find.text('보컬'));
    await tester.ensureVisible(find.byKey(BandDetailsView.regionDropdownKey));
    await tester.tap(find.byKey(BandDetailsView.regionDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('서울').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('마포구'));
    await tester.tap(find.text('마포구'));
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(BandDetailsView.introductionFieldKey),
    );
    await tester.enterText(
      find.byKey(BandDetailsView.introductionFieldKey),
      '홍대 인디 밴드',
    );
    await tester.pump();
    await tester.tap(find.byKey(BandDetailsView.nextButtonKey));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    await tester.pumpAndSettle();
    expect(bands.created.single.name, '새벽 세시');
    expect(bands.created.single.regionCode, 'SEOUL');
    expect(bands.created.single.districtCodes, ['11440']);
    expect(find.text('K7QX'), findsOneWidget);

    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeView), findsOneWidget);
    expect(
      await const FlutterSecureStorage().read(key: SecureStore.nextStepKey),
      NextStep.home.name,
    );
  });

  testWidgets('마이페이지 내 밴드 "+"로 단계 표시 없이 새 밴드를 만들면 마이페이지로 돌아온다', (tester) async {
    final bands = _FakeBandRepository();
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, bands: bands);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    ).read(routerProvider);
    router.go(AppRoutes.my);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(MyBandsSection.addButtonKey));
    await tester.tap(find.byKey(MyBandsSection.addButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(BandStartView), findsOneWidget);
    expect(find.byType(AppStepProgress), findsNothing);

    await tester.tap(find.byKey(BandStartView.createCardKey));
    await tester.pump();
    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(AppStepProgress), findsNothing);
    await tester.enterText(find.byKey(BandBasicsView.nameFieldKey), '새벽 세시');
    await tester.pump();
    await tester.tap(find.text('록'));
    await tester.ensureVisible(find.text('1~3년'));
    await tester.tap(find.text('1~3년'));
    await tester.pump();
    await tester.tap(find.byKey(BandBasicsView.nextButtonKey));
    await tester.pumpAndSettle();

    await tester.tap(find.text('보컬'));
    await tester.ensureVisible(find.byKey(BandDetailsView.regionDropdownKey));
    await tester.tap(find.byKey(BandDetailsView.regionDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('서울').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('마포구'));
    await tester.tap(find.text('마포구'));
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(BandDetailsView.introductionFieldKey),
    );
    await tester.enterText(
      find.byKey(BandDetailsView.introductionFieldKey),
      '홍대 인디 밴드',
    );
    await tester.pump();
    await tester.tap(find.byKey(BandDetailsView.nextButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(AppStepProgress), findsNothing);

    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    await tester.pumpAndSettle();
    expect(bands.created.single.name, '새벽 세시');

    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();

    expect(find.byType(MyPageView), findsOneWidget);
    expect(router.state.matchedLocation, AppRoutes.my);
  });

  testWidgets('밴드가 없으면 코드로 합류하고 완료 팝업을 닫으면 홈이다', (tester) async {
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.bandStart.name,
    });
    expect(find.byType(BandStartView), findsOneWidget);

    await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'K7QX');
    await tester.pump();
    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BandJoinedPopup.homeButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(HomeView), findsOneWidget);
    expect(
      await const FlutterSecureStorage().read(key: SecureStore.nextStepKey),
      NextStep.home.name,
    );
  });

  testWidgets('코드로 합류하고 팝업에서 밴드 프로필 보기를 누르면 그 밴드, 뒤로 가면 홈이다', (tester) async {
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.bandStart.name,
    });

    await tester.enterText(find.byKey(BandStartView.codeFieldKey), 'K7QX');
    await tester.pump();
    await tester.tap(find.byKey(BandStartView.nextButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BandInviteSheet.joinButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BandJoinedPopup.profileButtonKey));
    await tester.pumpAndSettle();

    expect(
      tester.widget<BandProfileView>(find.byType(BandProfileView)).bandId,
      1,
    );
    expect(find.byType(BandStartView), findsNothing);
    expect(
      await const FlutterSecureStorage().read(key: SecureStore.nextStepKey),
      NextStep.home.name,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('저장된 세션이 없으면 앱을 다시 켰을 때 로그인으로 간다', (tester) async {
    await _start(tester, {});

    expect(find.byType(LoginView), findsOneWidget);
  });

  // iOS가 가끔 `/`로 열고, 쌓인 화면을 모두 닫아도 `/`가 된다. 없는 화면 대신 세션에 맞는 첫 화면을 연다.
  for (final (name, stored, view) in [
    ('로그인했으면 홈', {SecureStore.accessTokenKey: 'a'}, HomeView),
    ('로그인 전이면 로그인', <String, String>{}, LoginView),
  ]) {
    testWidgets('`/`로 열면 $name으로 간다', (tester) async {
      await _start(tester, stored);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HighfiveApp)),
      );

      container.read(routerProvider).go(AppRoutes.root);
      await tester.pumpAndSettle();

      expect(find.byType(view), findsOneWidget);
    });
  }

  testWidgets('라인업에서 로그아웃을 시작하면 저장소 삭제 중에도 떠나고 다음 계정은 홈으로 간다', (tester) async {
    final store = SecureStore(const FlutterSecureStorage());
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, store: store);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    final router = container.read(routerProvider);
    final session = container.read(sessionProvider.notifier);
    router.go(AppRoutes.showLineupOf(1));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.showLineupOf(1));

    final resume = Completer<void>();
    unawaited(store.withSessionStorage(() => resume.future));
    final signingOut = session.signOut();
    await tester.pumpAndSettle();
    final pendingLocation = router.state.uri.path;
    resume.complete();
    await signingOut;
    await tester.pumpAndSettle();
    expect(find.byType(LoginView), findsOneWidget);
    await session.signIn(const Session(accessToken: 'b'));
    await tester.pumpAndSettle();
    expect(pendingLocation, AppRoutes.splash);
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('계정 교체 저장이 실패하면 이전 계정의 약관 시트 없이 로그인할 수 있다', (tester) async {
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.nextStepKey: NextStep.terms.name,
    }, store: _FailingTokenWrite());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    expect(find.byType(TermsAgreementSheet), findsOneWidget);

    await expectLater(
      container
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'b')),
      throwsStateError,
    );
    await tester.pumpAndSettle();

    expect(container.read(routerProvider).state.uri.path, AppRoutes.login);
    expect(find.byType(TermsAgreementSheet), findsNothing);
    expect(
      find.byKey(LoginView.buttonKey(SocialProvider.kakao)).hitTestable(),
      findsOneWidget,
    );
  });

  for (final signingOut in [true, false]) {
    testWidgets('${signingOut ? '로그아웃' : '계정 교체'}하면 이전 계정의 로컬 공연 미리보기가 지워진다', (
      tester,
    ) async {
      final local = LocalConcertCreationRepository();
      await _start(tester, {SecureStore.accessTokenKey: 'a'}, local: local);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HighfiveApp)),
      );

      await container
          .read(concertCreationRepositoryProvider)
          .create(
            FakeHostBandRepository.devBands.first,
            ConcertDraft(
              title: '미리보기',
              genres: const {ConcertGenre.rock},
              recruitTeamCount: 1,
              performDate: DateTime(2026, 12, 20),
              rentalFeeUndecided: true,
              rentalFeeText: '',
            ),
          );
      expect(local.concerts, hasLength(1));

      final router = container.read(routerProvider);
      router.go(AppRoutes.showLineupOf(1));
      await tester.pumpAndSettle();
      final session = container.read(sessionProvider.notifier);
      if (signingOut) {
        await session.signOut();
      } else {
        await session.signIn(const Session(accessToken: 'b'));
      }
      await tester.pumpAndSettle();

      expect(find.byType(signingOut ? LoginView : HomeView), findsOneWidget);
      expect(local.concerts, isEmpty);
      expect(
        container.read(routerProvider).state.matchedLocation,
        signingOut ? AppRoutes.login : AppRoutes.home,
      );
    });
  }

  testWidgets('로그인 버튼을 누르면 홈으로 가고, 다시 켜도 홈이다', (tester) async {
    await _start(tester, {});

    await tester.tap(find.byKey(LoginView.buttonKey(SocialProvider.kakao)));
    await tester.pumpAndSettle();
    expect(find.byType(HomeView), findsOneWidget);

    // 같은 저장소 상태로 앱을 새로 띄운다.
    final stored = await const FlutterSecureStorage().readAll();
    await tester.pumpWidget(const SizedBox());
    await _start(tester, stored);
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('마이페이지에는 로그아웃이 없고, 설정에서 로그아웃하면 로그인으로 가고 다시 켜도 로그인이다', (
    tester,
  ) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});

    await tester.tap(find.text('마이 페이지').last);
    await tester.pumpAndSettle();
    expect(find.byType(MyPageView), findsOneWidget);
    expect(find.text('로그아웃'), findsNothing);

    ProviderScope.containerOf(tester.element(find.byType(MyPageView)))
        .read(routerProvider)
        .push(AppRoutes.settings);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(SettingsView.signOutKey), 100);
    await tester.tap(find.byKey(SettingsView.signOutKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginView), findsOneWidget);

    final stored = await const FlutterSecureStorage().readAll();
    await tester.pumpWidget(const SizedBox());
    await _start(tester, stored);
    expect(find.byType(LoginView), findsOneWidget);
  });

  testWidgets(
    '마이페이지 수정하기는 단계 표시 없는 프로필 화면을 저장된 값으로 열고, 저장하면 마이페이지에 바뀐 프로필을 보인다',
    (tester) async {
      final profile = _FakeProfileRepository(nextStep: NextStep.home);
      await _start(tester, {SecureStore.accessTokenKey: 'a'}, profile: profile);
      await tester.tap(find.text('마이 페이지').last);
      await tester.pumpAndSettle();
      expect(find.text('두현'), findsOneWidget);

      await tester.tap(find.byKey(MyProfileSection.editButtonKey));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileInfoView), findsOneWidget);
      expect(find.byType(AppStepProgress), findsNothing);
      expect(find.byKey(ProfileInfoView.greetingKey), findsNothing);
      expect(
        tester
            .widget<AppTextField>(find.byKey(ProfileInfoView.nicknameFieldKey))
            .controller
            ?.text,
        '두현',
      );

      await tester.enterText(
        find.byKey(ProfileInfoView.nicknameFieldKey),
        '하은',
      );
      await tester.pump(ProfileViewModel.nicknameValidationDelay);
      await tester.tap(find.byKey(ProfileInfoView.checkButtonKey));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(ProfileInfoView.nextButtonKey));
      await tester.tap(find.byKey(ProfileInfoView.nextButtonKey));
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePhotoView), findsOneWidget);
      expect(find.byType(AppStepProgress), findsNothing);

      await tester.tap(find.byKey(ProfilePhotoView.submitButtonKey));
      await tester.pumpAndSettle();

      expect(find.byType(ProfilePhotoView), findsNothing);
      expect(find.byType(ProfileInfoView), findsNothing);
      expect(find.byType(MyPageView), findsOneWidget);
      expect(find.text('하은'), findsOneWidget);
      expect(profile.saved.single.nickname, '하은');
      expect(
        profile.saved.single.profileImageUrl,
        _FakeProfileRepository.savedImageUrl,
      );
    },
  );

  /// 마이페이지에서 "수정하기"로 프로필 수정(정보 화면)을 연다.
  Future<_FakeProfileRepository> openProfileEdit(WidgetTester tester) async {
    final profile = _FakeProfileRepository(nextStep: NextStep.home);
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, profile: profile);
    await tester.tap(find.text('마이 페이지').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MyProfileSection.editButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileInfoView), findsOneWidget);
    return profile;
  }

  Finder dialogButtons() => find.descendant(
    of: find.byType(AppDialog),
    matching: find.byType(AppButton),
  );

  testWidgets('프로필 수정에서 바뀐 것이 없으면 상단 뒤로 가기·이전 모두 묻지 않고 마이페이지로 닫는다', (
    tester,
  ) async {
    final profile = await openProfileEdit(tester);

    await tester.tap(find.byKey(ProfileInfoView.topBackKey));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(ProfileInfoView), findsNothing);
    expect(find.byType(MyPageView), findsOneWidget);

    await tester.tap(find.byKey(MyProfileSection.editButtonKey));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ProfileInfoView.leaveButtonKey));
    await tester.tap(find.byKey(ProfileInfoView.leaveButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(MyPageView), findsOneWidget);
    expect(profile.saved, isEmpty);
  });

  testWidgets('프로필 수정에서 고친 뒤 상단 뒤로 가기는 묻고, 계속하기면 남고 그만두기면 저장 없이 닫는다', (
    tester,
  ) async {
    final profile = await openProfileEdit(tester);
    await tester.enterText(find.byKey(ProfileInfoView.nicknameFieldKey), '하은');
    await tester.pump();

    await tester.tap(find.byKey(ProfileInfoView.topBackKey));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);
    await tester.tap(dialogButtons().first);
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(ProfileInfoView), findsOneWidget);
    expect(find.text('하은'), findsOneWidget);

    await tester.tap(find.byKey(ProfileInfoView.topBackKey));
    await tester.pumpAndSettle();
    await tester.tap(dialogButtons().last);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileInfoView), findsNothing);
    expect(find.byType(MyPageView), findsOneWidget);
    expect(find.text('두현'), findsOneWidget);
    expect(profile.saved, isEmpty);
  });

  testWidgets('프로필 수정에서 고친 뒤 이전·시스템 뒤로 가기도 묻는다', (tester) async {
    await openProfileEdit(tester);
    await tester.enterText(find.byKey(ProfileInfoView.nicknameFieldKey), '하은');
    await tester.pump();

    await tester.ensureVisible(find.byKey(ProfileInfoView.leaveButtonKey));
    await tester.tap(find.byKey(ProfileInfoView.leaveButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);
    await tester.tap(dialogButtons().first);
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);
    expect(find.byType(ProfileInfoView), findsOneWidget);
  });

  testWidgets('프로필 수정 사진 화면의 상단 뒤로 가기는 고친 값 그대로 정보 화면에 돌아온다', (tester) async {
    await openProfileEdit(tester);
    await tester.ensureVisible(find.byKey(ProfileInfoView.nextButtonKey));
    await tester.tap(find.byKey(ProfileInfoView.nextButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePhotoView), findsOneWidget);

    await tester.tap(find.byKey(ProfilePhotoView.topBackKey));
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(ProfilePhotoView), findsNothing);
    expect(find.byType(ProfileInfoView), findsOneWidget);
  });

  testWidgets('대표자 위임·내보내기 뒤에는 공연 만들기의 주최 밴드 목록을 다시 받는다', (tester) async {
    final hostBands = _CountingHostBands();
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
    }, hostBands: hostBands);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeView)),
    );
    final before = hostBands.clears;

    container.read(bandMembersRevisionProvider.notifier).bump();
    await tester.pump();

    expect(hostBands.clears, before + 1);
  });

  testWidgets('위임 제한 팝업의 위임하러 가기는 그 밴드 프로필을 연다', (tester) async {
    final account = _FakeAccountRepository(
      const WithdrawalCheck(
        blockers: [
          (
            type: WithdrawalBlockerType.leaderHasMembers,
            bandId: 3,
            bandName: '새벽세시',
            memberCount: 2,
            concertTitle: null,
          ),
        ],
      ),
    );
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, account: account);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HomeView)),
    ).read(routerProvider);

    router.push(AppRoutes.settings);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(WithdrawalRow.rowKey), 100);
    await tester.tap(find.byKey(WithdrawalRow.rowKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(account.withdrawCalls, 0);
    expect(
      tester.widget<BandProfileView>(find.byType(BandProfileView)).bandId,
      3,
    );
  });

  testWidgets('설정에서 탈퇴하면 세션과 로그인 계정이 지워지고 로그인으로 간다', (tester) async {
    final account = _FakeAccountRepository();
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
      SecureStore.providerKey: SocialProvider.kakao.name,
    }, account: account);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HomeView)),
    ).read(routerProvider);

    router.push(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.byKey(SettingsView.loginAccountKey), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(WithdrawalRow.rowKey), 100);
    await tester.tap(find.byKey(WithdrawalRow.rowKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(account.withdrawCalls, 1);
    expect(find.byType(LoginView), findsOneWidget);
    final stored = await const FlutterSecureStorage().readAll();
    expect(stored[SecureStore.accessTokenKey], isNull);
    expect(stored[SecureStore.providerKey], isNull);
  });

  testWidgets(
    '로그인 상태에서 공연 경로를 열면 하단 탭 없이 공연 페이지를 보이고, 수정 화면이 등록됐을 때만 정보 수정을 켠다',
    (tester) async {
      await _start(tester, {SecureStore.accessTokenKey: 'a'});
      final router = ProviderScope.containerOf(
        tester.element(find.byType(HighfiveApp)),
      ).read(routerProvider);

      unawaited(router.push(AppRoutes.showOf('12')));
      await tester.pumpAndSettle();

      expect(find.byType(ConcertDetailView), findsOneWidget);
      expect(find.byType(AppBottomNavBar), findsNothing);
      final edit = tester.widget<AppButton>(
        find.descendant(
          of: find.byType(ConcertPageHeader),
          matching: find.byType(AppButton),
        ),
      );
      expect(
        edit.onPressed != null,
        !router.configuration
            .findMatch(Uri.parse(AppRoutes.showEditOf('12')))
            .isError,
      );
    },
  );

  testWidgets('마이페이지의 각 공연에서 셋리스트와 밴드 프로필을 왕복하면 같은 목록이 보인다', (tester) async {
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      myConcertIds: _sampleIds,
      lineup: _ParticipantSetlists(),
    );
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    ).read(routerProvider);
    router.go(AppRoutes.my);
    await tester.pumpAndSettle();

    for (final concert in FakeMyConcertsRepository.samples) {
      final card = find.byKey(MyConcertsSection.cardKey(concert.concertId));
      final item = card.evaluate().isNotEmpty
          ? card
          : find.byKey(MyConcertsSection.historyKey(concert.concertId));
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();

      expect(
        router.state.matchedLocation,
        AppRoutes.showOf('${concert.concertId}'),
      );
      expect(
        find.descendant(
          of: find.byType(ConcertDetailView),
          matching: find.text(concert.title),
        ),
        findsWidgets,
      );

      final band =
          FakeMyConcertsRepository.participantSamples[concert.concertId]!.first;
      final avatar = find.byWidgetPredicate(
        (widget) =>
            widget is ShowTeamAvatar &&
            !widget.recruiting &&
            widget.name == band.name,
      );
      await tester.ensureVisible(avatar);
      await tester.pumpAndSettle();
      await tester.tap(avatar);
      await tester.pumpAndSettle();
      expect(
        router.state.matchedLocation,
        AppRoutes.showSetlistOf('${concert.concertId}', '${band.bandId}'),
      );
      expect(find.byType(SetlistView), findsOneWidget);
      final setlist = tester.widget<SetlistView>(find.byType(SetlistView));
      expect(setlist.concertId, concert.concertId);
      expect(setlist.bandId, band.bandId);
      await tester.tap(find.byKey(SetlistBandCard.profileKey));
      await tester.pumpAndSettle();
      expect(
        router.state.matchedLocation,
        AppRoutes.showBandOf('${concert.concertId}', '${band.bandId}'),
      );
      expect(find.byType(ConcertBandProfileView), findsOneWidget);
      expect(find.text(concert.title), findsOneWidget);
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(
        router.state.matchedLocation,
        AppRoutes.showSetlistOf('${concert.concertId}', '${band.bandId}'),
      );
      expect(find.byType(SetlistView), findsOneWidget);
      await tester.tap(find.byKey(SetlistView.backKey));
      await tester.pumpAndSettle();
      expect(
        router.state.matchedLocation,
        AppRoutes.showOf('${concert.concertId}'),
      );
      expect(find.byType(ConcertDetailView), findsOneWidget);

      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, AppRoutes.my);
      expect(find.byType(MyPageView), findsOneWidget);
      expect(item, findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  for (final returnBeforeSuccess in [false, true]) {
    testWidgets(
      returnBeforeSuccess
          ? '수정 화면 삭제 완료 전에 목록으로 돌아와도 늦은 성공 뒤 카드가 사라지고 목록에 머문다'
          : '수정 화면에서 삭제 완료 후 마이페이지를 다시 열면 삭제한 카드가 사라진다',
      (tester) async {
        final deletion = Completer<void>();
        await _start(
          tester,
          {SecureStore.accessTokenKey: 'a'},
          concerts: FakeConcertRepository(
            concerts: [
              FakeConcertRepository.sample.copyWith(
                status: ConcertStatus.preparing,
                myPermissions: const ConcertPermissions(
                  isHostLeader: true,
                  isTeamLeader: true,
                ),
              ),
              ...FakeMyConcertsRepository.samples.skip(1),
            ],
          ),
          deletion: deletion,
          myConcertIds: _sampleIds,
        );
        final router = ProviderScope.containerOf(
          tester.element(find.byType(HighfiveApp)),
        ).read(routerProvider);
        final card = find.byKey(MyConcertsSection.cardKey(12));
        router.go(AppRoutes.my);
        await tester.pumpAndSettle();
        expect(card, findsOneWidget);
        await tester.ensureVisible(card);
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('concert_delete')), findsNothing);
        await tester.tap(find.text('정보 수정'));
        await tester.pumpAndSettle();
        expect(find.byType(ConcertEditView), findsOneWidget);
        final scoped = ProviderScope.containerOf(
          tester.element(find.byType(ConcertEditView)),
        );
        final hide = find.byKey(const ValueKey('concert_delete'));
        await tester.ensureVisible(hide);
        await tester.pumpAndSettle();
        await tester.tap(hide);
        await tester.pumpAndSettle();
        final popup = find.byType(ShowConfirmPopup);
        final popupRoute = ModalRoute.of(tester.element(popup))!;
        await tester.tap(
          find.descendant(of: popup, matching: find.byType(AppButton)).at(1),
        );
        // 확인창의 역방향 전환만 끝낸다. 명령 진행 표시의 반복 애니메이션은 기다리지 않는다.
        await tester.pump();
        await tester.pump(popupRoute.reverseTransitionDuration);
        expect(
          scoped.read(concertManagementViewModelProvider(12)).submitting,
          isTrue,
        );

        if (returnBeforeSuccess) {
          router.go(AppRoutes.my);
          await tester.pumpAndSettle();
          expect(router.state.matchedLocation, AppRoutes.my);
          // 복귀 재조회가 삭제보다 먼저 끝나 이전 카드가 남는 순서를 확정한다.
          expect(card, findsOneWidget);
        }
        deletion.complete();
        await tester.pumpAndSettle();
        if (!returnBeforeSuccess) {
          expect(router.state.matchedLocation, AppRoutes.home);
          router.go(AppRoutes.my);
          await tester.pumpAndSettle();
        }

        expect(router.state.matchedLocation, AppRoutes.my);
        expect(find.byType(MyPageView), findsOneWidget);
        expect(card, findsNothing);
        expect(find.byKey(MyConcertsSection.cardKey(990001)), findsOneWidget);
        expect(find.byKey(MyConcertsSection.failureKey), findsNothing);
        expect(find.byType(ShowConfirmPopup), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('진행 중인 공연이 있으면 바로가기 대신 공연 카드를 열고 상세와 하단 탭을 왕복한다', (tester) async {
    const concert = FakeConcertRepository.sample;
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      myConcertIds: [concert.concertId],
      tickets: _UnpublishedTickets(),
    );
    final card = find.byType(LiveHomeConcertCard);
    final title = find.descendant(of: card, matching: find.text(concert.title));
    expect(find.byKey(HomeView.createConcertKey), findsNothing);
    expect(find.byKey(HomeView.findRecruitmentsKey), findsNothing);
    expect(tester.widget<LiveHomeConcertCard>(card).bands, isNotEmpty);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ConcertDetailView>(find.byType(ConcertDetailView))
          .concertId,
      concert.concertId,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    Finder tab(int index) => find.descendant(
      of: find.byType(AppBottomNavBar),
      matching: find.text(MainShell.tabs[index].label),
    );
    await tester.tap(tab(1));
    await tester.pumpAndSettle();
    expect(find.byType(RecruitmentListView), findsOneWidget);
    await tester.tap(tab(0));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(find.byKey(HomeView.createConcertKey), findsNothing);
  });

  testWidgets('홈에서 공연 열고 팀 모집하기 → 주최 밴드를 고르면 공연 만들기가 열리고, 닫으면 홈이다', (
    tester,
  ) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});

    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsOneWidget);
    await capture(tester, 'flow-1-host-selection');
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(2)));
    await tester.pump();
    await tester.tap(find.byKey(HostBandPickerSheet.nextKey));
    await tester.pumpAndSettle();

    final creation = tester.widget<ConcertCreationView>(
      find.byType(ConcertCreationView),
    );
    expect(creation.hostBand.id, 2);
    await capture(tester, 'flow-2-creation-form');

    await tester.tap(
      find.descendant(
        of: find.byType(ConcertCreationView),
        matching: find.byType(AppIconButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ConcertCreationView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('밴드 선택 시트는 하단 탭까지 덮고, 닫으면 공연 만들기를 열지 않는다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});

    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    // 하단 탭 자리는 시트가 덮는다. 눌러도 밑의 마이페이지 탭으로 바뀌지 않는다.
    await tester.tapAt(
      tester.getBottomRight(find.byType(AppBottomNavBar)) -
          const Offset(24, 24),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsOneWidget);
    expect(find.byType(MyPageView), findsNothing);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(find.byType(ConcertCreationView), findsNothing);
    expect(find.byType(MyPageView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('다른 화면 아래에서 밴드 선택 시트가 닫혀도 돌아오면 다시 고를 수 있다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    final sheet = ModalRoute.of(
      tester.element(find.byType(HostBandPickerSheet)),
    )!;
    final navigator = sheet.navigator!;
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
    );
    await tester.pumpAndSettle();
    navigator.removeRoute(sheet);
    await tester.pumpAndSettle();

    navigator.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(2)));
    await tester.pump();
    await tester.tap(find.byKey(HostBandPickerSheet.nextKey));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ConcertCreationView>(find.byType(ConcertCreationView))
          .hostBand
          .id,
      2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('일반 멤버만 있으면 안내하고 열린 시트에서 대표 밴드가 하나로 줄면 바로 폼을 연다', (tester) async {
    const path = 'GET /api/v1/users/me/bands';
    const first = {'bandId': 41, 'name': '첫 팀', 'role': 'LEADER'};
    const second = {'bandId': 42, 'name': '둘째 팀', 'role': 'LEADER'};
    final api = ChatApiStub()
      ..reply(path, {
        'bands': [
          {'bandId': 43, 'name': '셋째 팀', 'role': 'MEMBER'},
        ],
      })
      ..reply(path, {
        'bands': [first, second],
      })
      ..reply(path, {
        'bands': [second],
      });
    final dio = chatTestDio(api);
    final leaders = RemoteHostBandRepository(HostBandService(dio));
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      hostBands: leaders,
      creation: ConcertCreationRepository.remote(
        ConcertCreationService(dio),
        leaders,
      ),
    );
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(find.byType(ConcertCreationView), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(41)));
    await tester.pump();
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(HostBandPickerSheet)),
    );
    scope.invalidate(hostBandsProvider);
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(
      tester
          .widget<ConcertCreationView>(find.byType(ConcertCreationView))
          .hostBand
          .id,
      42,
    );
    expect(api.requestsTo(path), hasLength(3));
    expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
  });

  testWidgets('주최 밴드 없이 생성 주소를 push해도 선택 시트와 생성 폼으로 이어진다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );

    container.read(routerProvider).push(AppRoutes.showNew);
    await tester.pumpAndSettle();

    expect(find.byType(HostBandPickerSheet), findsOneWidget);
    expect(find.byType(ConcertCreationView), findsNothing);
    expect(
      container.read(routerProvider).state.matchedLocation,
      AppRoutes.showNew,
    );
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(1)));
    await tester.pump();
    await tester.tap(find.byKey(HostBandPickerSheet.nextKey));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ConcertCreationView>(find.byType(ConcertCreationView))
          .hostBand
          .id,
      1,
    );
  });

  testWidgets('대표 밴드 응답 전에 뒤로 가면 늦게 도착한 목록이 생성 폼을 열지 않는다', (tester) async {
    const path = 'GET /api/v1/users/me/bands';
    final api = ChatApiStub();
    final requested = Completer<void>();
    final pending = api.hold(path, requested: requested);
    final leaders = RemoteHostBandRepository(HostBandService(chatTestDio(api)));
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, hostBands: leaders);
    await tester.tap(find.byKey(HomeView.createConcertKey));
    final timeout = tester.binding.clock.fromNowBy(chatTestTimeout);
    while (!requested.isCompleted) {
      expect(tester.binding.clock.now().isBefore(timeout), isTrue);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(api.requestsTo(path), hasLength(1));
    expect(find.byType(HostBandPickerSheet), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    pending.complete({
      'bands': [
        {'bandId': 42, 'name': '대표 밴드', 'role': 'LEADER'},
      ],
    });
    await tester.pumpAndSettle();

    expect(find.byType(HomeView), findsOneWidget);
    expect(find.byType(ConcertCreationView), findsNothing);
    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('작성하던 공연에서 장소 검색을 열고 뒤로 가면 같은 폼으로 돌아온다', (tester) async {
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      hostBands: FakeHostBandRepository(
        bands: [FakeHostBandRepository.devBands.first],
      ),
    );
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    const title = '작성 중인 공연';
    await tester.enterText(find.byKey(ConcertCreationView.titleKey), title);
    final field = find.byKey(ConcertCreationView.venueKey);
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(find.byType(ConcertVenueSearchView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConcertCreationView), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('위치 확인을 취소하면 목록을 유지하고 최종 선택한 주소와 서버 지역 코드를 반영한다', (tester) async {
    // 네이티브 SDK 없이 카카오 응답의 위치와 주소가 함께 저장되는지 확인한다.
    final messenger = tester.binding.defaultBinaryMessenger;
    final sdk = ChannelType.sdk.channel;
    messenger.setMockMethodCallHandler(sdk, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(sdk, null));
    final local = LocalConcertCreationRepository();
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      hostBands: FakeHostBandRepository(
        bands: [FakeHostBandRepository.devBands.first],
      ),
      venueSearch: _VenueSearch.new,
      local: local,
      regions: const [RecruitRegion(code: 'SEOUL', name: '서울특별시')],
    );
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    final venueField = find.byKey(ConcertCreationView.venueKey);
    await tester.ensureVisible(venueField);
    await tester.tap(venueField);
    await tester.pumpAndSettle();

    const query = '테스트홀';
    await tester.enterText(
      find.byKey(const ValueKey('venueSearch_field')),
      query,
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    const selectedAddress = '서울 마포구 14';
    final address = find.text(selectedAddress);
    final results = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(address, 240, scrollable: results);
    final offset = tester.state<ScrollableState>(results).position.pixels;
    expect(offset, greaterThan(0));
    await tester.tap(address);
    await tester.pumpAndSettle();
    expect(find.byType(ConcertVenueConfirmationView), findsOneWidget);
    await tester.tap(find.byKey(ConcertVenueConfirmationView.searchAgainKey));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertVenueSearchView), findsOneWidget);
    expect(tester.state<ScrollableState>(results).position.pixels, offset);

    await tester.tap(address);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(results).position.pixels, offset);

    await tester.tap(address);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(ConcertVenueConfirmationView.detailKey),
      '지하 1층',
    );
    await tester.tap(find.byKey(ConcertVenueConfirmationView.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertCreationView), findsOneWidget);
    final chosen = tester.widget<AppTextField>(venueField);
    expect(chosen.controller!.text, query);
    final chosenAddress = tester
        .widget<AppTextField>(find.byKey(ConcertCreationView.addressKey))
        .controller!
        .text;
    expect(chosenAddress, '$selectedAddress 지하 1층');
    final formScroll = Scrollable.of(tester.element(venueField));
    formScroll.position.jumpTo(formScroll.position.minScrollExtent);
    await tester.pumpAndSettle();
    await _submitConcert(tester, '지역 코드 확인');
    final saved = local.concerts.values.single.draft.venue!;
    expect(saved.region, 'SEOUL');
    expect(saved.address, chosenAddress);
    expect(saved.coordinates, (latitude: 37.5484, longitude: 126.9201));
  });

  testWidgets('장소 없이 위치 확인 경로에 들어오면 검색 화면으로 돌아간다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    ).read(routerProvider);
    router.go(AppRoutes.showNewPlaceConfirm);
    await tester.pumpAndSettle();
    expect(find.byType(ConcertVenueSearchView), findsOneWidget);
    expect(router.state.matchedLocation, AppRoutes.showNewPlace);
    expect(tester.takeException(), isNull);
  });

  testWidgets('목록 조회를 재시도해 단일 밴드 폼을 연 뒤 대표가 바뀌면 생성하지 않는다', (tester) async {
    const path = 'GET /api/v1/users/me/bands';
    final api = ChatApiStub()
      ..offline(path)
      ..reply(path, {
        'bands': [
          {'bandId': 42, 'name': '참여 밴드', 'role': 'LEADER'},
        ],
      })
      ..reply(path, {
        'bands': [
          {'bandId': 42, 'name': '참여 밴드', 'role': 'MEMBER'},
        ],
      });
    final dio = chatTestDio(api);
    final leaders = RemoteHostBandRepository(HostBandService(dio));
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      hostBands: leaders,
      creation: ConcertCreationRepository.remote(
        ConcertCreationService(dio),
        leaders,
      ),
    );
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(find.byType(ConcertCreationView), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ConcertCreationView), findsOneWidget);
    expect(find.byType(HostBandPickerSheet), findsNothing);
    await _submitConcert(tester, '권한 변경 확인');
    expect(api.requestsTo(path), hasLength(3));
    expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
    expect(find.byType(ConcertCreationView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('대표 밴드 목록을 다시 읽는 동안 작성 중인 공연 제목을 유지한다', (tester) async {
    const path = 'GET /api/v1/users/me/bands';
    const bands = {
      'bands': [
        {'bandId': 42, 'name': '대표 밴드', 'role': 'LEADER'},
      ],
    };
    final api = ChatApiStub()..reply(path, bands);
    final pending = api.hold(path);
    final dio = chatTestDio(api);
    final leaders = RemoteHostBandRepository(HostBandService(dio));
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      hostBands: leaders,
      creation: ConcertCreationRepository.remote(
        ConcertCreationService(dio),
        leaders,
      ),
    );
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    const draft = '작성 중인 제목';
    await tester.enterText(find.byKey(ConcertCreationView.titleKey), draft);
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(ConcertCreationView)),
    );
    final subscription = scope.listen(hostBandsProvider, (_, _) {});
    addTearDown(subscription.close);
    scope.invalidate(hostBandsProvider);
    await tester.pump();
    expect(find.text(draft), findsOneWidget);
    pending.complete(bands);
    await tester.pumpAndSettle();
    expect(find.text(draft), findsOneWidget);
    expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
  });

  testWidgets('검증된 실제 주최 밴드를 extra로 주면 선택 없이 폼을 연다', (tester) async {
    final api = ChatApiStub()
      ..reply('GET /api/v1/users/me/bands', {
        'bands': [
          {'bandId': 42, 'name': '대표 밴드', 'role': 'LEADER'},
        ],
      });
    final leaders = RemoteHostBandRepository(HostBandService(chatTestDio(api)));
    final band = (await tester.runAsync(leaders.fetchHostBands))!.single;
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, hostBands: leaders);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );

    container.read(routerProvider).push(AppRoutes.showNew, extra: band);
    await tester.pumpAndSettle();

    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(
      tester
          .widget<ConcertCreationView>(find.byType(ConcertCreationView))
          .hostBand,
      same(band),
    );
  });

  testWidgets('공용 라우트에서 임시 밴드를 고르고 만들면 원격 없이 로컬 ID를 돌려준다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    final result = container.read(routerProvider).push<int>(AppRoutes.showNew);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HostBandPickerSheet.nextKey));
    await tester.pumpAndSettle();
    await _submitConcert(tester, '로컬 미리보기');

    expect(await result.timeout(const Duration(seconds: 5)), -1);
    expect(find.byType(ConcertCreationView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    await capture(tester, 'flow-3-local-created-return-home');
  });

  testWidgets('세션 종료가 시작되면 열린 시트와 새로 연 시트의 대표 밴드 조회를 차단한다', (tester) async {
    const path = 'GET /api/v1/users/me/bands';
    final api = ChatApiStub()
      ..reply(path, {
        'bands': [
          {'bandId': 41, 'name': '첫 대표 밴드', 'role': 'LEADER'},
          {'bandId': 42, 'name': '둘째 대표 밴드', 'role': 'LEADER'},
        ],
      });
    final dio = chatTestDio(api);
    final leaders = RemoteHostBandRepository(HostBandService(dio));
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      hostBands: leaders,
      creation: ConcertCreationRepository.remote(
        ConcertCreationService(dio),
        leaders,
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    expect(find.byKey(HostBandPickerSheet.optionKey(41)), findsOneWidget);
    expect(api.requestsTo(path), hasLength(1));

    // 로그아웃 응답이 지연되어 토큰이 남아 있어도 시트는 새 요청을 할 수 없다.
    container.read(chatSessionGateProvider.notifier).close();
    await tester.pumpAndSettle();
    expect(container.read(sessionProvider).value?.accessToken, 'a');
    expect(find.byKey(HostBandPickerSheet.emptyKey), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(find.byType(ErrorView), findsOneWidget);
    expect(api.requestsTo(path), hasLength(1));
    expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();

    api.reply(path, {
      'bands': [
        {'bandId': 52, 'name': '새 계정의 밴드', 'role': 'LEADER'},
      ],
    });
    await container
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'b'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    expect(find.byType(HostBandPickerSheet), findsNothing);
    expect(
      tester
          .widget<ConcertCreationView>(find.byType(ConcertCreationView))
          .hostBand
          .id,
      52,
    );
    expect(api.requestsTo(path), hasLength(2));
  });

  group('공연 생성 직후', () {
    const recruit = ValueKey('concertCreated_recruit');
    const later = ValueKey('concertCreated_later');
    final created = FakeConcertRepository.sample.copyWith(
      status: ConcertStatus.preparing,
      recruitment: null,
      myPermissions: const ConcertPermissions(
        isHostLeader: true,
        isTeamLeader: true,
      ),
    );
    final show = AppRoutes.showOf('${created.concertId}');
    late _RecruitPostDetails posts;
    late _CreatedConcertDetails details;

    Future<ProviderContainer> create(
      WidgetTester tester, {
      bool direct = false,
    }) async {
      const path = 'GET /api/v1/users/me/bands';
      final bands = {
        'bands': [
          {'bandId': created.hostBandId, 'name': '주최 팀', 'role': 'LEADER'},
        ],
      };
      final api = ChatApiStub()
        ..reply(path, bands)
        ..reply('POST /api/v1/concerts', {
          'concertId': created.concertId,
        }, status: 201);
      final recheck = api.hold(path);
      final dio = chatTestDio(api);
      final leaders = RemoteHostBandRepository(HostBandService(dio));
      posts = _RecruitPostDetails();
      details = _CreatedConcertDetails(created);
      await _start(
        tester,
        {SecureStore.accessTokenKey: 'a'},
        hostBands: leaders,
        creation: ConcertCreationRepository.remote(
          ConcertCreationService(dio),
          leaders,
        ),
        concerts: details,
        recruitPosts: posts,
      );
      final root = ProviderScope.containerOf(
        tester.element(find.byType(HighfiveApp)),
      );
      final router = root.read(routerProvider);
      if (direct) {
        router.go(AppRoutes.showNew);
      } else {
        await tester.tap(find.byKey(HomeView.createConcertKey));
      }
      await tester.pumpAndSettle();
      await _fillConcert(tester, created.title);
      final submit = find.byKey(ConcertCreationView.submitKey);
      await tester.tap(submit);
      await tester.pump();
      await tester.tap(submit);
      expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
      expect(find.byKey(recruit), findsNothing);
      recheck.complete(bands);
      await tester.pumpAndSettle();
      expect(
        api.requestsTo('POST /api/v1/concerts').single.data['bandId'],
        created.hostBandId,
      );
      expect(router.state.matchedLocation, show);
      expect(
        tester
            .widget<ConcertInfoTab>(find.byType(ConcertInfoTab))
            .detail
            .concertId,
        created.concertId,
      );
      expect(find.byKey(recruit).hitTestable(), findsOneWidget);
      expect(find.byKey(later).hitTestable(), findsOneWidget);
      expect(posts.submissions, isEmpty);
      return root;
    }

    testWidgets('나중에 하기는 정보 탭을 유지하고 새로고침과 재진입에도 반복하지 않는다', (tester) async {
      final root = await create(tester);
      final router = root.read(routerProvider);
      final popup = find.byType(Dialog);
      expect(
        find.descendant(
          of: popup,
          matching: find.byWidgetPredicate(
            (widget) => widget is AppIcon && widget.icon == AppIcons.check,
          ),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<AppButton>(find.byKey(later)).variant,
        AppButtonVariant.weak,
      );
      await capture(tester, 'concert-created');
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      expect(find.byKey(recruit).hitTestable(), findsOneWidget);
      await capture(tester, 'concert-created-320');
      await tester.tap(find.byKey(later));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, show);
      expect(find.byType(ConcertInfoTab), findsOneWidget);
      expect(find.byType(RecruitPostLoadSheet), findsNothing);
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(ConcertDetailView)),
      );
      scope.invalidate(concertDetailProvider(created.concertId));
      await tester.pumpAndSettle();
      expect(find.byKey(recruit), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, AppRoutes.home);
      router.go(show);
      await tester.pumpAndSettle();
      expect(find.byType(ConcertInfoTab), findsOneWidget);
      expect(find.byKey(recruit), findsNothing);
      expect(posts.submissions, isEmpty);
    });

    testWidgets('같은 내용으로 다시 읽어도 정보 탭의 모집 버튼에서 공고 작성을 연다', (tester) async {
      final root = await create(tester);
      await tester.tap(find.byKey(later));
      await tester.pumpAndSettle();
      final button = find.descendant(
        of: find.byType(ShowProgressCard),
        matching: find.byType(AppButton),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(ConcertDetailView)),
      );
      final before = tester
          .widget<ConcertInfoTab>(find.byType(ConcertInfoTab))
          .detail;
      final fresh = await scope.refresh(
        concertDetailProvider(created.concertId).future,
      );
      expect(fresh, before);
      expect(fresh, isNot(same(before)));

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(RecruitPostLoadSheet), findsOneWidget);
      await tester.tap(find.byKey(RecruitPostLoadSheet.loadKey));
      await tester.pumpAndSettle();
      expect(
        root.read(routerProvider).state.matchedLocation,
        AppRoutes.showRecruitNewOf('${created.concertId}'),
      );
      expect(find.byKey(RecruitPostCreateView.formKey), findsOneWidget);
      expect(posts.submissions, isEmpty);
    });

    testWidgets('계정 전환 뒤에는 이전 생성 안내나 공고 작성 화면을 열지 않는다', (tester) async {
      final root = await create(tester);
      final oldAction = tester
          .widget<AppButton>(find.byKey(recruit))
          .onPressed!;
      await root
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'b'));
      await tester.pumpAndSettle();
      oldAction();
      await tester.pumpAndSettle();
      expect(find.byKey(recruit), findsNothing);
      expect(find.byType(RecruitPostLoadSheet), findsNothing);
      expect(find.byType(RecruitPostCreateView), findsNothing);
      expect(posts.submissions, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('공고를 불러오는 동안 참여 해제되면 누르기 전에 기존 정보를 닫는다', (tester) async {
      await create(tester);
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(ConcertDetailView)),
      );
      await tester.tap(find.byKey(recruit));
      await tester.pumpAndSettle();
      expect(find.byType(RecruitPostLoadSheet), findsOneWidget);
      details.accessLost = true;
      await scope.refresh(concertDetailProvider(created.concertId).future);
      await tester.pumpAndSettle();
      expect(find.byType(RecruitPostLoadSheet), findsNothing);
      expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
      expect(posts.submissions, isEmpty);
    });

    for (final inSheet in [false, true]) {
      testWidgets('${inSheet ? '불러오기' : '생성 안내'} 중 참여 권한을 잃으면 이전 선택은 무효다', (
        tester,
      ) async {
        final root = await create(tester);
        final scope = ProviderScope.containerOf(
          tester.element(find.byType(ConcertDetailView)),
        );
        if (inSheet) {
          await tester.tap(find.byKey(recruit));
          await tester.pumpAndSettle();
        }
        final action = tester
            .widget<AppButton>(
              find.byKey(inSheet ? RecruitPostLoadSheet.loadKey : recruit),
            )
            .onPressed!;
        details.accessLost = true;
        await scope.refresh(concertDetailProvider(created.concertId).future);
        // 다음 프레임 전에도 이미 확인된 권한 변경을 무시하면 안 된다.
        action();
        await tester.pumpAndSettle();
        expect(root.read(routerProvider).state.matchedLocation, show);
        expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
        expect(find.byKey(recruit), findsNothing);
        expect(find.byType(RecruitPostLoadSheet), findsNothing);
        expect(posts.submissions, isEmpty);
        details.accessLost = false;
        scope.invalidate(concertDetailProvider(created.concertId));
        await tester.pumpAndSettle();
        expect(find.byType(ConcertInfoTab), findsOneWidget);
        expect(find.byKey(recruit), findsNothing);
      });
    }

    testWidgets('직접 연 생성 화면에서도 불러오기를 고르면 새 공연의 공고 작성 폼만 연다', (tester) async {
      final root = await create(tester, direct: true);
      final router = root.read(routerProvider);
      await tester.tap(find.byKey(recruit));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<RecruitPostLoadSheet>(find.byType(RecruitPostLoadSheet))
            .concert,
        created,
      );
      await capture(tester, 'concert-created-load');
      await tester.tap(find.byKey(RecruitPostLoadSheet.loadKey));
      await tester.pumpAndSettle();
      expect(
        router.state.matchedLocation,
        AppRoutes.showRecruitNewOf('${created.concertId}'),
      );
      expect(find.byKey(RecruitPostCreateView.formKey), findsOneWidget);
      expect(posts.submissions, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, show);
      expect(find.byKey(recruit), findsNothing);
    });

    testWidgets('먼저 수정하고 저장하면 다시 묻거나 공고를 작성하지 않고 상세로 돌아온다', (tester) async {
      final root = await create(tester);
      await tester.tap(find.byKey(recruit));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(RecruitPostLoadSheet.editKey));
      await tester.pumpAndSettle();
      const title = '공연명 변경';
      await tester.enterText(
        find.byKey(const ValueKey('concertEdit_title')),
        title,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(ShowConfirmPopup),
              matching: find.byType(AppButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(root.read(routerProvider).state.matchedLocation, show);
      expect(
        tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab)).detail.title,
        title,
      );
      expect(find.byKey(recruit), findsNothing);
      expect(find.byType(RecruitPostLoadSheet), findsNothing);
      expect(posts.submissions, isEmpty);
    });
  });

  for (final origin in [AppRoutes.home, AppRoutes.my]) {
    testWidgets('$origin 공연 생성 후 서버가 반환한 상세로 가고 뒤로 가면 출발 탭이다', (tester) async {
      const leaderId = 42;
      final concert = FakeMyConcertsRepository.samples.last;
      final api = ChatApiStub()
        ..reply('GET /api/v1/users/me/bands', {
          'bands': [
            {'bandId': leaderId, 'name': '새 밴드', 'role': 'LEADER'},
            {'bandId': 57, 'name': '참여 밴드', 'role': 'MEMBER'},
          ],
        })
        ..reply('POST /api/v1/concerts', {
          'concertId': concert.concertId,
        }, status: 201);
      final dio = chatTestDio(api);
      final leaders = RemoteHostBandRepository(HostBandService(dio));
      await _start(
        tester,
        {SecureStore.accessTokenKey: 'a'},
        hostBands: leaders,
        creation: ConcertCreationRepository.remote(
          ConcertCreationService(dio),
          leaders,
        ),
      );
      final router = ProviderScope.containerOf(
        tester.element(find.byType(HighfiveApp)),
      ).read(routerProvider);
      if (origin == AppRoutes.my) {
        router.go(AppRoutes.my);
        await tester.pumpAndSettle();
      }
      final create = origin == AppRoutes.home
          ? find.byKey(HomeView.createConcertKey)
          : find.descendant(
              of: find.byType(MyConcertsSection),
              matching: find.byType(AppButton),
            );
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(find.byType(HostBandPickerSheet), findsNothing);
      expect(
        tester
            .widget<ConcertCreationView>(find.byType(ConcertCreationView))
            .hostBand
            .id,
        leaderId,
      );
      expect(api.requestsTo('GET /api/v1/users/me/bands'), hasLength(1));
      expect(api.requestsTo('POST /api/v1/concerts'), isEmpty);
      await _submitConcert(tester, concert.title);

      expect(
        api.requestsTo('POST /api/v1/concerts').single.data['bandId'],
        leaderId,
      );
      expect(
        router.state.matchedLocation,
        AppRoutes.showOf('${concert.concertId}'),
      );
      expect(
        tester
            .widget<ConcertDetailView>(find.byType(ConcertDetailView))
            .concertId,
        concert.concertId,
      );
      expect(find.byType(ConcertCreationView), findsNothing);
      // 이 응답은 이미 공고가 있고 주최 권한이 없는 공연이다.
      expect(
        find.byKey(const ValueKey('concertCreated_recruit')),
        findsNothing,
      );
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, origin);
      expect(
        find.byType(origin == AppRoutes.home ? HomeView : MyPageView),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('홈에서 로컬 미리보기를 생성하면 음수 ID로 상세를 열지 않고 홈에 돌아온다', (tester) async {
    final local = LocalConcertCreationRepository();
    await _start(tester, {SecureStore.accessTokenKey: 'a'}, local: local);
    await tester.tap(find.byKey(HomeView.createConcertKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(1)));
    await tester.pump();
    await tester.tap(find.byKey(HostBandPickerSheet.nextKey));
    await tester.pumpAndSettle();
    await _submitConcert(tester, '로컬 공연');

    expect(local.concerts.keys.single, isNegative);
    expect(find.byType(HomeView), findsOneWidget);
    expect(find.byType(ConcertDetailView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('모집 중인 공연 찾기는 팀 모집 탭으로 간다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});

    await tester.tap(find.byKey(HomeView.findRecruitmentsKey));
    await tester.pumpAndSettle();

    expect(find.byType(RecruitmentListView), findsOneWidget);
  });

  testWidgets('홈 모집 중 공고의 제목 줄은 팀 모집 탭으로 간다', (tester) async {
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      recruiting: const [
        RecruitPostSummary(
          recruitPostId: 7,
          title: '소음공장 합동공연',
          posterImageUrl: null,
          genres: [],
          region: '서울 마포구',
          closed: false,
          deadline: null,
          careerLevel: null,
          joinedTeamCount: 1,
          recruitTeamCount: 3,
          favorite: false,
          performDate: '2026-12-20',
        ),
      ],
    );

    await tester.ensureVisible(find.byKey(HomeRecruitingSection.seeAllKey));
    await tester.tap(find.byKey(HomeRecruitingSection.seeAllKey));
    await tester.pumpAndSettle();

    expect(find.byType(RecruitmentListView), findsOneWidget);
  });

  testWidgets('prod도 저장한 공고 탭을 주소로 바로 연다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    ProviderScope.containerOf(tester.element(find.byType(HighfiveApp)))
        .read(routerProvider)
        .go(AppRoutes.mySavedPosts);
    await tester.pumpAndSettle();

    expect(find.byType(RecruitFavoriteListBody), findsOneWidget);
    expect(find.text('오합지졸2'), findsOneWidget);
  });

  testWidgets('팀 모집 탭의 저장 아이콘은 마이페이지 저장한 공고 탭을 연다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    ).read(routerProvider)..go(AppRoutes.recruit);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('recruitList_favorites')));
    await tester.pumpAndSettle();

    expect(router.state.matchedLocation, AppRoutes.my);
    expect(find.byType(RecruitFavoriteListBody), findsOneWidget);
    expect(find.text('오합지졸2'), findsOneWidget);

    // 내 활동으로 바꿀 수 있다.
    await tester.tap(find.text('내 활동'));
    await tester.pumpAndSettle();
    expect(find.byType(RecruitFavoriteListBody), findsNothing);
    expect(find.byType(MyPageView), findsOneWidget);
  });

  testWidgets('저장한 공고가 없으면 공고 둘러보기로 팀 모집 탭에 간다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    final favorites = container.read(recruitFavoriteRepositoryProvider);
    for (final post in (await favorites.fetchFavorites(page: 1)).items) {
      await favorites.setFavorite(post.recruitPostId, favorite: false);
    }
    container.read(routerProvider).go(AppRoutes.mySavedPosts);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(RecruitFavoriteListBody.browseKey));
    await tester.pumpAndSettle();

    expect(find.byType(RecruitmentListView), findsOneWidget);
  });

  testWidgets('홈 모집 중 공고 카드는 공고 상세를 열고, 돌아오면 다시 읽는다', (tester) async {
    final homePosts = FakeRecruitPostListRepository(
      posts: const [
        RecruitPostSummary(
          recruitPostId: 7,
          title: '소음공장 합동공연',
          posterImageUrl: null,
          genres: [],
          region: '서울 마포구',
          closed: false,
          deadline: null,
          careerLevel: null,
          joinedTeamCount: 1,
          recruitTeamCount: 3,
          favorite: false,
        ),
      ],
    );
    final details = _RecruitPostDetails();
    await _start(
      tester,
      {SecureStore.accessTokenKey: 'a'},
      homePosts: homePosts,
      recruitPosts: details,
    );
    final router = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    ).read(routerProvider);

    await tester.ensureVisible(find.byKey(HomeRecruitingSection.cardKey(7)));
    await tester.tap(find.byKey(HomeRecruitingSection.cardKey(7)));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, AppRoutes.recruitDetailOf('7'));
    expect(find.byType(RecruitPostDetailView), findsOneWidget);
    expect(details.fetched, [7]);

    router.pop();
    await tester.pumpAndSettle();

    expect(find.byType(HomeView), findsOneWidget);
    expect(homePosts.requests, hasLength(2));
  });

  testWidgets('다른 탭에서 홈으로 돌아오면 모집 중 공고를 다시 읽는다', (tester) async {
    final homePosts = FakeRecruitPostListRepository();
    await _start(tester, {
      SecureStore.accessTokenKey: 'a',
    }, homePosts: homePosts);
    expect(homePosts.requests, hasLength(1));

    final router = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    ).read(routerProvider);
    router.go(AppRoutes.recruit);
    await tester.pumpAndSettle();
    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(homePosts.requests, hasLength(2));
  });

  testWidgets('팀 모집 검색은 하단 탭 없이 열리고 뒤로 가면 탭으로 돌아온다', (tester) async {
    await _start(tester, {SecureStore.accessTokenKey: 'a'});
    ProviderScope.containerOf(tester.element(find.byType(HighfiveApp)))
        .read(routerProvider)
        .go(AppRoutes.recruit);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('recruitList_search')));
    await tester.pumpAndSettle();

    expect(find.byType(RecruitSearchView), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RecruitSearchView),
        matching: find.byType(AppBottomNavBar),
      ),
      findsNothing,
    );
    expect(find.byType(AppBottomNavBar).hitTestable(), findsNothing);

    await tester.tap(find.byKey(const ValueKey('recruitSearch_back')));
    await tester.pumpAndSettle();

    expect(find.byType(RecruitSearchView), findsNothing);
    expect(find.byType(RecruitmentListView), findsOneWidget);
  });
}
