import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/auth/data/dto/codes_response_dto.dart';
import 'package:highfive/features/auth/data/dto/my_info_dto.dart';
import 'package:highfive/features/auth/data/dto/nickname_availability_dto.dart';
import 'package:highfive/features/auth/data/dto/profile_dto.dart';
import 'package:highfive/features/auth/data/repositories/profile_repository.dart';
import 'package:highfive/features/auth/data/services/profile_service.dart';
import 'package:highfive/features/auth/models/my_profile.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/nickname_check_result.dart';
import 'package:highfive/features/auth/models/profile_draft.dart';
import 'package:highfive/features/auth/models/profile_failure.dart';

/// 서버 대신 정해진 응답이나 [error]를 돌려주고 보낸 요청을 기록한다.
class _FakeProfileService extends ProfileService {
  _FakeProfileService([this.error, this.myInfo = _savedInfo]) : super(Dio());

  static const _savedInfo = MyInfoDto(
    nickname: '두현',
    profileImageUrl: null,
    genreCodes: ['ROCK'],
    genreCustomName: null,
    positionCodes: ['VOCAL'],
    positionCustomName: null,
  );

  final AppException? error;
  final MyInfoDto myInfo;
  ProfileRequestDto? request;
  int codesFetchCount = 0;

  @override
  Future<CodesResponseDto> fetchCodes() async {
    codesFetchCount++;
    if (error case final error?) throw error;
    return const CodesResponseDto(
      genres: [
        CodeDto(code: 'ROCK', name: '록'),
        CodeDto(code: 'INDIE', name: '인디'),
        CodeDto(code: 'ETC', name: '기타'),
      ],
      positions: [
        CodeDto(code: 'VOCAL', name: '보컬'),
        CodeDto(code: 'BASS', name: '베이스'),
        CodeDto(code: 'CUSTOM', name: '직접입력'),
      ],
    );
  }

  @override
  Future<NicknameAvailabilityDto> checkNickname(String nickname) async {
    if (error case final error?) throw error;
    return const NicknameAvailabilityDto(
      available: false,
      reason: 'DUPLICATED',
    );
  }

  @override
  Future<MyInfoDto> fetchMyInfo() async {
    if (error case final error?) throw error;
    return myInfo;
  }

  @override
  Future<ProfileResponseDto> saveProfile(ProfileRequestDto request) async {
    this.request = request;
    if (error case final error?) throw error;
    return const ProfileResponseDto(status: 'ACTIVE', nextStep: 'BAND_START');
  }
}

void main() {
  test('선택지는 한 번만 받고 다음부터는 받아 둔 것을 돌려준다', () async {
    final service = _FakeProfileService();
    final repository = ProfileRepository(service);

    final first = await repository.fetchOptions();
    final second = await repository.fetchOptions();

    expect(first.genres.first, (code: 'ROCK', label: '록'));
    expect(first.positions.first, (code: 'VOCAL', label: '보컬'));
    expect(second, same(first));
    expect(service.codesFetchCount, 1);
  });

  test('선택지를 못 받으면 ProfileFailure로 던지고, 다음에 다시 받는다', () async {
    final service = _FakeProfileService(const NetworkException());
    final repository = ProfileRepository(service);

    await expectLater(
      repository.fetchOptions(),
      throwsA(
        isA<ProfileFailure>().having(
          (failure) => failure.reason,
          'reason',
          ProfileFailureReason.network,
        ),
      ),
    );
    await expectLater(
      repository.fetchOptions(),
      throwsA(isA<ProfileFailure>()),
    );
    expect(service.codesFetchCount, 2);
  });

  test('닉네임 확인 결과를 모델로 돌려준다', () async {
    final repository = ProfileRepository(_FakeProfileService());

    expect(
      await repository.checkNickname('두현'),
      NicknameCheckResult.duplicated,
    );
  });

  test('직접입력을 골랐으면 앞뒤 공백을 뺀 값을 보내고 nextStep을 돌려준다', () async {
    final service = _FakeProfileService();
    final repository = ProfileRepository(service);

    final nextStep = await repository.saveProfile(
      const ProfileDraft(
        nickname: '두현',
        genreCodes: ['ROCK', 'ETC'],
        genreCustomName: '  시티팝 ',
        positionCodes: ['VOCAL', 'CUSTOM'],
        positionCustomName: '하모니카',
      ),
    );

    expect(nextStep, NextStep.bandStart);
    expect(service.request?.toJson(), {
      'nickname': '두현',
      'genreCodes': ['ROCK', 'ETC'],
      'genreCustomName': '시티팝',
      'positionCodes': ['VOCAL', 'CUSTOM'],
      'positionCustomName': '하모니카',
      'profileImageUrl': null,
    });
  });

  test('직접입력을 고르지 않았으면 입력칸에 남은 값이 있어도 null로 보낸다', () async {
    final service = _FakeProfileService();
    final repository = ProfileRepository(service);

    await repository.saveProfile(
      const ProfileDraft(
        nickname: '두현',
        genreCodes: ['ROCK'],
        genreCustomName: '시티팝',
        positionCodes: ['VOCAL'],
        positionCustomName: '하모니카',
        profileImageUrl: 'https://cdn.test/users/12/profile/a.jpg',
      ),
    );

    expect(service.request?.genreCustomName, isNull);
    expect(service.request?.positionCustomName, isNull);
    expect(
      service.request?.profileImageUrl,
      'https://cdn.test/users/12/profile/a.jpg',
    );
  });

  test('서버 오류를 실패 이유로 바꾼다', () async {
    for (final (error, expected) in [
      (const NetworkException(), ProfileFailureReason.network),
      (
        const ApiException(statusCode: 409, code: 'USER_001'),
        ProfileFailureReason.nicknameTaken,
      ),
      (
        const ApiException(statusCode: 400, code: 'COMMON_004'),
        ProfileFailureReason.invalidInput,
      ),
      (
        const ApiException(statusCode: 400, code: 'USER_003'),
        ProfileFailureReason.termsRequired,
      ),
      (
        const ApiException(statusCode: 404, code: 'USER_005'),
        ProfileFailureReason.userNotFound,
      ),
      (
        const ApiException(statusCode: 500, code: 'COMMON_005'),
        ProfileFailureReason.unknown,
      ),
      (UnknownApiException(Exception()), ProfileFailureReason.unknown),
    ]) {
      final repository = ProfileRepository(_FakeProfileService(error));

      await expectLater(
        repository.saveProfile(
          const ProfileDraft(
            nickname: '두현',
            genreCodes: ['ROCK'],
            positionCodes: ['VOCAL'],
          ),
        ),
        throwsA(
          isA<ProfileFailure>().having(
            (failure) => failure.reason,
            'reason',
            expected,
          ),
        ),
        reason: '$error',
      );
    }
  });

  test('저장된 프로필을 모델로 돌려준다', () async {
    final repository = ProfileRepository(_FakeProfileService());

    expect(
      await repository.fetchSavedProfile(),
      const ProfileDraft(
        nickname: '두현',
        genreCodes: ['ROCK'],
        positionCodes: ['VOCAL'],
      ),
    );
  });

  group('마이페이지 내 프로필', () {
    test('장르·포지션 코드를 선택지 이름으로 바꿔 고른 순서대로 돌려준다', () async {
      final repository = ProfileRepository(
        _FakeProfileService(
          null,
          const MyInfoDto(
            nickname: '하은',
            profileImageUrl: 'https://cdn.example.com/me.png',
            genreCodes: ['INDIE', 'ROCK'],
            genreCustomName: null,
            positionCodes: ['BASS'],
            positionCustomName: null,
          ),
        ),
      );

      expect(
        await repository.fetchMyProfile(),
        const MyProfile(
          nickname: '하은',
          profileImageUrl: 'https://cdn.example.com/me.png',
          genres: ['인디', '록'],
          positions: ['베이스'],
        ),
      );
    });

    test('직접입력은 사용자가 쓴 값을, 비었으면 선택지 이름을 보인다', () async {
      final repository = ProfileRepository(
        _FakeProfileService(
          null,
          const MyInfoDto(
            nickname: '하은',
            profileImageUrl: null,
            genreCodes: ['ETC'],
            genreCustomName: ' 시티팝 ',
            positionCodes: ['CUSTOM'],
            positionCustomName: null,
          ),
        ),
      );

      final profile = await repository.fetchMyProfile();

      expect(profile?.genres, ['시티팝']);
      expect(profile?.positions, ['직접입력']);
    });

    test('앱이 모르는 코드는 코드 글자를 보이지 않고 뺀다', () async {
      final repository = ProfileRepository(
        _FakeProfileService(
          null,
          const MyInfoDto(
            nickname: '하은',
            profileImageUrl: null,
            genreCodes: ['ROCK', 'NEW_GENRE'],
            genreCustomName: null,
            positionCodes: ['NEW_POSITION'],
            positionCustomName: null,
          ),
        ),
      );

      final profile = await repository.fetchMyProfile();

      expect(profile?.genres, ['록']);
      expect(profile?.positions, isEmpty);
    });

    test('아직 프로필을 만들지 않았으면 null이고 선택지는 받지 않는다', () async {
      final service = _FakeProfileService(
        null,
        const MyInfoDto(
          nickname: null,
          profileImageUrl: null,
          genreCodes: [],
          genreCustomName: null,
          positionCodes: [],
          positionCustomName: null,
        ),
      );

      expect(await ProfileRepository(service).fetchMyProfile(), isNull);
      expect(service.codesFetchCount, 0);
    });

    test('연결 실패는 ProfileFailure로 던진다', () async {
      final repository = ProfileRepository(
        _FakeProfileService(const NetworkException()),
      );

      await expectLater(
        repository.fetchMyProfile(),
        throwsA(
          isA<ProfileFailure>().having(
            (failure) => failure.reason,
            'reason',
            ProfileFailureReason.network,
          ),
        ),
      );
    });
  });

  test('내 정보 조회에서 회원이 없으면(AUTH_004) 로그아웃할 이유로 던진다', () async {
    final repository = ProfileRepository(
      _FakeProfileService(
        const ApiException(statusCode: 404, code: 'AUTH_004'),
      ),
    );

    await expectLater(
      repository.fetchSavedProfile(),
      throwsA(
        isA<ProfileFailure>().having(
          (failure) => failure.reason,
          'reason',
          ProfileFailureReason.userNotFound,
        ),
      ),
    );
  });

  test('닉네임 확인 중 연결 실패도 ProfileFailure로 던진다', () async {
    final repository = ProfileRepository(
      _FakeProfileService(const NetworkException()),
    );

    await expectLater(
      repository.checkNickname('두현'),
      throwsA(
        isA<ProfileFailure>().having(
          (failure) => failure.reason,
          'reason',
          ProfileFailureReason.network,
        ),
      ),
    );
  });
}
