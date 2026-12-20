import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_codes_dto.dart';
import 'package:highfive/features/bands/data/dto/band_profile_dto.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/repositories/remote_band_profile_repository.dart';
import 'package:highfive/features/bands/data/services/band_profile_service.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';

/// 서버 대신 정해진 선택지를 돌려준다.
class _FakeBandService extends BandService {
  _FakeBandService() : super(Dio());

  @override
  Future<BandCodesDto> fetchCodes() async => const BandCodesDto(
    genres: [
      BandCodeDto(code: 'ROCK', name: '록'),
      BandCodeDto(code: 'INDIE', name: '인디'),
      BandCodeDto(code: 'ETC', name: '기타'),
    ],
    positions: [
      BandCodeDto(code: 'VOCAL', name: '보컬'),
      BandCodeDto(code: 'DRUM', name: '드럼'),
      BandCodeDto(code: 'CUSTOM', name: '직접입력'),
    ],
    careerLevels: [BandCodeDto(code: 'Y1_TO_3', name: '1~3년')],
    regions: [BandCodeDto(code: 'SEOUL', name: '서울')],
  );
}

/// 서버 대신 [profile]이나 [error]를 돌려주고 시·군·구 요청 수를 센다.
/// 공연 목록은 [concerts]나 [concertsError]를 돌려준다.
class _FakeProfileService extends BandProfileService {
  _FakeProfileService({
    this.profile,
    this.error,
    this.concerts = const [],
    this.concertsError,
  }) : super(Dio());

  final BandProfileDto? profile;
  final AppException? error;
  final List<BandConcertDto> concerts;
  final AppException? concertsError;
  int districtFetchCount = 0;

  @override
  Future<BandProfileDto> fetchProfile(int bandId) async {
    if (error case final error?) throw error;
    return profile!;
  }

  /// 저장 요청. [updateError]가 있으면 그것을 던진다.
  final updates = <BandUpdateRequestDto>[];
  AppException? updateError;

  @override
  Future<BandProfileDto> updateProfile(
    int bandId,
    BandUpdateRequestDto request,
  ) async {
    updates.add(request);
    if (updateError case final error?) throw error;
    return profile!;
  }

  @override
  Future<BandConcertListDto> fetchConcerts(int bandId) async {
    if (concertsError case final error?) throw error;
    return BandConcertListDto(concerts: concerts);
  }

  /// 위임·내보내기 요청 (`leader:3:7` 꼴).
  final manageCalls = <String>[];

  @override
  Future<BandProfileDto> delegateLeader(int bandId, int userId) async {
    manageCalls.add('leader:$bandId:$userId');
    if (error case final error?) throw error;
    return profile!;
  }

  @override
  Future<BandProfileDto> removeMember(int bandId, int userId) async {
    manageCalls.add('remove:$bandId:$userId');
    if (error case final error?) throw error;
    return profile!;
  }

  @override
  Future<List<BandCodeDto>> fetchDistricts(String regionCode) async {
    districtFetchCount++;
    return const [
      BandCodeDto(code: 'ALL', name: '서울 전체'),
      BandCodeDto(code: '11440', name: '마포구'),
      BandCodeDto(code: '11410', name: '서대문구'),
    ];
  }

  @override
  Future<MyBandListDto> fetchMyBands() async {
    if (error case final error?) throw error;
    return const MyBandListDto(
      bands: [MyBandDto(bandId: 3, name: '새벽세시', profileImageUrl: null)],
    );
  }
}

BandProfileDto _dto({
  List<String> genreCodes = const ['ROCK'],
  String? genreCustomName,
  List<String> districtCodes = const [],
  List<String> snsLinks = const [],
  List<BandMemberDto> members = const [],
  String? careerLevel = 'Y1_TO_3',
  String? regionCode = 'SEOUL',
  String? myRole,
  bool isMyBand = true,
  String? inviteCode = 'K7QX',
}) => BandProfileDto(
  bandId: 3,
  name: '새벽세시',
  genreCodes: genreCodes,
  genreCustomName: genreCustomName,
  positionCodes: const ['VOCAL'],
  positionCustomName: null,
  careerLevel: careerLevel,
  memberCount: 4,
  regionCode: regionCode,
  districtCodes: districtCodes,
  introduction: '  홍대 밴드  ',
  profileImageUrl: null,
  snsLinks: snsLinks,
  photos: const ['https://img.test/1.jpg'],
  videos: const ['https://youtu.be/x'],
  members: members,
  isMyBand: isMyBand,
  inviteCode: inviteCode,
  myRole: myRole,
);

(RemoteBandProfileRepository, _FakeProfileService) _repository({
  BandProfileDto? profile,
  AppException? error,
  List<BandConcertDto> concerts = const [],
  AppException? concertsError,
}) {
  final service = _FakeProfileService(
    profile: profile,
    error: error,
    concerts: concerts,
    concertsError: concertsError,
  );
  return (
    RemoteBandProfileRepository(service, BandRepository(_FakeBandService())),
    service,
  );
}

void main() {
  test('홈 초대는 실제 팀원 수를 읽고 공연 이력과 지역 코드를 요청하지 않는다', () async {
    final (repository, service) = _repository(
      profile: _dto(
        districtCodes: ['11440'],
        members: const [
          BandMemberDto(
            userId: 2,
            nickname: null,
            profileImageUrl: null,
            role: 'LEADER',
            positionCodes: [],
            positionCustomName: null,
          ),
        ],
      ),
      concertsError: const NetworkException(),
    );
    expect(await repository.fetchInvite(3), (code: 'K7QX', memberCount: 1));
    expect(service.districtFetchCount, 0);
  });

  test('다른 팀의 코드·빈 코드·잘못된 코드·다른 ID의 응답을 숨긴다', () async {
    for (final dto in [
      _dto(isMyBand: false),
      _dto(inviteCode: null),
      _dto(inviteCode: '    '),
      _dto(inviteCode: 'K7QX2'),
    ]) {
      expect(await _repository(profile: dto).$1.fetchInvite(3), isNull);
    }
    expect(await _repository(profile: _dto()).$1.fetchInvite(4), isNull);
  });

  test('초대 조회 중 사라졌거나 권한을 잃은 밴드는 숨기고 네트워크 오류는 구별한다', () async {
    for (final error in [
      const ApiException(statusCode: 403, code: 'AUTH_005'),
      const ApiException(statusCode: 404, code: 'BAND_004'),
    ]) {
      expect(await _repository(error: error).$1.fetchInvite(3), isNull);
    }
    await expectLater(
      _repository(error: const NetworkException()).$1.fetchInvite(3),
      throwsA(isA<BandFailure>()),
    );
  });

  test('코드를 표시 이름으로 바꾸고 사진·영상·소개·코드를 담는다', () async {
    final (repository, _) = _repository(profile: _dto());

    final profile = (await repository.fetchProfile(3))!;

    expect(profile.genres, ['록']);
    expect(profile.careerLevel, '1~3년 연주');
    expect(profile.region, '서울');
    expect(profile.intro, '홍대 밴드');
    expect(profile.isMyBand, isTrue);
    expect(profile.inviteCode, 'K7QX');
    expect(profile.media, const [
      BandMedia.photo(imageUrl: 'https://img.test/1.jpg'),
      BandMedia.video(url: 'https://youtu.be/x'),
    ]);
    expect(profile.concerts, isEmpty);
  });

  test('직접 입력 코드는 쓴 값을, 모르는 코드는 빼고 보인다', () async {
    final (repository, _) = _repository(
      profile: _dto(
        genreCodes: ['ROCK', 'NEW_CODE', 'ETC'],
        genreCustomName: ' 시티팝 ',
      ),
    );

    final profile = (await repository.fetchProfile(3))!;

    expect(profile.genres, ['록', '시티팝']);
  });

  test('직접 입력 값이 비었으면 선택지 이름을 보인다', () async {
    final (repository, _) = _repository(
      profile: _dto(genreCodes: ['ETC'], genreCustomName: null),
    );

    expect((await repository.fetchProfile(3))!.genres, ['기타']);
  });

  test('모르는 연주 기간·지역은 숨긴다', () async {
    final (repository, _) = _repository(
      profile: _dto(careerLevel: 'OVER_5Y', regionCode: null),
    );

    final profile = (await repository.fetchProfile(3))!;

    expect(profile.careerLevel, isNull);
    expect(profile.region, isNull);
  });

  test('시·군·구는 이름을 붙이고 시·도마다 한 번만 받는다', () async {
    final (repository, service) = _repository(
      profile: _dto(districtCodes: ['11440', '11410']),
    );

    expect((await repository.fetchProfile(3))!.region, '서울 마포구, 서대문구');
    await repository.fetchProfile(3);
    expect(service.districtFetchCount, 1);
  });

  test('ALL이면 시·군·구를 받지 않고 전체로 보인다', () async {
    final (repository, service) = _repository(
      profile: _dto(districtCodes: ['ALL']),
    );

    expect((await repository.fetchProfile(3))!.region, '서울 전체');
    expect(service.districtFetchCount, 0);
  });

  test('팀원은 대표자 여부·포지션 이름·빈 닉네임 대체를 담는다', () async {
    final (repository, _) = _repository(
      profile: _dto(
        members: const [
          BandMemberDto(
            userId: 7,
            nickname: '민지',
            profileImageUrl: null,
            role: 'LEADER',
            positionCodes: ['VOCAL', 'CUSTOM'],
            positionCustomName: '키보드',
          ),
          BandMemberDto(
            userId: 8,
            nickname: null,
            profileImageUrl: null,
            role: 'MEMBER',
            positionCodes: ['DRUM'],
            positionCustomName: null,
          ),
        ],
      ),
    );

    final members = (await repository.fetchProfile(3))!.members;

    expect(members, const [
      BandMember(
        userId: 7,
        nickname: '민지',
        positions: ['보컬', '키보드'],
        isLeader: true,
      ),
      BandMember(
        userId: 8,
        nickname: RemoteBandProfileRepository.unknownNickname,
        positions: ['드럼'],
        isLeader: false,
      ),
    ]);
  });

  test('SNS 칩 글자는 계정 아이디나 도메인이다', () {
    String label(String url) => RemoteBandProfileRepository.snsLabelOf(url);

    expect(label('https://www.instagram.com/dawn3/'), '@dawn3');
    expect(label('https://x.com/dawn3'), '@dawn3');
    expect(label('https://www.youtube.com/@dawn3'), '@dawn3');
    expect(label('https://blog.naver.com/dawn3'), 'blog.naver.com');
    expect(label('https://instagram.com'), 'instagram.com');
    expect(label('dawn3'), 'dawn3');
  });

  test('우리 밴드 공연을 함께 읽고 상태를 티켓 태그로 바꾼다', () async {
    final (repository, _) = _repository(
      profile: _dto(),
      concerts: const [
        BandConcertDto(
          concertId: 12,
          title: '소음공장 합동공연',
          posterImageUrl: 'https://img.test/poster.jpg',
          performDate: '2026-12-19',
          startTime: '19:00:00',
          region: '서울 마포구',
          status: 'SELLING',
          isHost: true,
          teamCount: 3,
        ),
        BandConcertDto(
          concertId: 13,
          title: '날짜 미정 공연',
          posterImageUrl: null,
          performDate: null,
          startTime: null,
          region: null,
          status: 'PREPARING',
          isHost: false,
          teamCount: 1,
        ),
        BandConcertDto(
          concertId: 14,
          title: '새 상태 공연',
          posterImageUrl: null,
          performDate: '2027-01-02',
          startTime: null,
          region: null,
          status: 'SALE_PAUSED',
          isHost: false,
          teamCount: 2,
        ),
      ],
    );

    final concerts = (await repository.fetchProfile(3))!.concerts;

    expect(concerts.map((c) => c.concertId), [12, 13, 14]);
    expect(
      concerts.first,
      const BandConcert(
        concertId: 12,
        title: '소음공장 합동공연',
        posterImageUrl: 'https://img.test/poster.jpg',
        performDate: '2026-12-19',
        startTime: '19:00:00',
        region: '서울 마포구',
        teamCount: 3,
        isHost: true,
        ticketStatus: BandConcertTicketStatus.onSale,
      ),
    );
    expect(concerts[1].performDate, isNull);
    expect(concerts[1].ticketStatus, BandConcertTicketStatus.beforeSale);
    expect(concerts[2].ticketStatus, BandConcertTicketStatus.closed);
  });

  test('공연 목록을 읽다가 밴드가 없어지면(BAND_004) null이다', () async {
    final (repository, _) = _repository(
      profile: _dto(),
      concertsError: const ApiException(statusCode: 404, code: 'BAND_004'),
    );

    expect(await repository.fetchProfile(3), isNull);
  });

  test('공연 목록을 읽지 못하면 프로필도 실패로 알린다', () async {
    final (repository, _) = _repository(
      profile: _dto(),
      concertsError: const NetworkException(),
    );

    await expectLater(
      repository.fetchProfile(3),
      throwsA(
        isA<BandFailure>().having(
          (f) => f.reason,
          'reason',
          BandFailureReason.network,
        ),
      ),
    );
  });

  test('없는 밴드(BAND_004)는 null이다', () async {
    final (repository, _) = _repository(
      error: const ApiException(statusCode: 404, code: 'BAND_004'),
    );

    expect(await repository.fetchProfile(1), isNull);
  });

  test('연결 실패는 network, 그 밖의 서버 오류는 unknown 실패다', () async {
    final (offline, _) = _repository(error: const NetworkException());
    final (broken, _) = _repository(
      error: const ApiException(statusCode: 500, code: 'COMMON_001'),
    );

    await expectLater(
      offline.fetchProfile(3),
      throwsA(
        isA<BandFailure>().having(
          (f) => f.reason,
          'reason',
          BandFailureReason.network,
        ),
      ),
    );
    await expectLater(
      broken.fetchMyBands(),
      throwsA(
        isA<BandFailure>().having(
          (f) => f.reason,
          'reason',
          BandFailureReason.unknown,
        ),
      ),
    );
  });

  test('내 밴드 목록을 사진·이름으로 돌려준다', () async {
    final (repository, _) = _repository();

    expect(await repository.fetchMyBands(), [
      (bandId: 3, name: '새벽세시', profileImageUrl: null),
    ]);
  });

  test('내 역할이 LEADER일 때만 대표자로 본다', () async {
    for (final (role, leader) in [
      ('LEADER', true),
      ('MEMBER', false),
      (null, false),
    ]) {
      final (repository, _) = _repository(profile: _dto(myRole: role));

      expect(
        (await repository.fetchProfile(3))!.amLeader,
        leader,
        reason: '$role',
      );
    }
  });

  test('위임·내보내기는 서버에 보내고 바뀐 프로필을 화면 모델로 돌려준다', () async {
    final (repository, service) = _repository(
      profile: _dto(
        myRole: 'MEMBER',
        members: const [
          BandMemberDto(
            userId: 7,
            nickname: '임선우',
            profileImageUrl: null,
            role: 'LEADER',
            positionCodes: ['DRUM'],
            positionCustomName: null,
          ),
        ],
      ),
    );

    final delegated = await repository.delegateLeader(3, 7);
    await repository.removeMember(3, 8);

    expect(service.manageCalls, ['leader:3:7', 'remove:3:8']);
    expect(delegated.amLeader, isFalse);
    expect(delegated.members.single.isLeader, isTrue);
    expect(delegated.members.single.positions, ['드럼']);
  });

  test('위임·내보내기 실패는 연결이면 network, 서버 거절이면 unknown이다', () async {
    for (final (error, reason) in [
      (const NetworkException(), BandFailureReason.network),
      (
        const ApiException(statusCode: 403, code: 'AUTH_005'),
        BandFailureReason.unknown,
      ),
      (
        const ApiException(statusCode: 404, code: 'BAND_005'),
        BandFailureReason.unknown,
      ),
    ]) {
      final (repository, _) = _repository(error: error);

      for (final call in [
        () => repository.delegateLeader(3, 7),
        () => repository.removeMember(3, 7),
      ]) {
        await expectLater(
          call(),
          throwsA(isA<BandFailure>().having((f) => f.reason, 'reason', reason)),
          reason: '$error',
        );
      }
    }
  });

  group('프로필 수정', () {
    const form = BandProfileForm(
      name: '새벽세시',
      genreCodes: ['ROCK'],
      positionCodes: ['VOCAL'],
      careerLevel: 'Y1_TO_3',
      regionCode: 'SEOUL',
      districtCodes: ['11440'],
      introduction: '홍대 밴드',
    );

    test('실제 요청 본문은 SNS·영상·사진을 별도 순서로 보내고 빈 목록도 보낸다', () async {
      final (repository, service) = _repository(profile: _dto());
      await repository.updateProfile(
        3,
        form.copyWith(
          snsUrls: ['https://example.com/contact'],
          photoUrls: ['https://img.test/b.jpg', 'https://img.test/a.jpg'],
          videoUrls: [
            'https://youtube.com/watch?v=b&t=42',
            'https://youtu.be/a?si=x%2By',
          ],
        ),
      );
      final body = service.updates.single.toJson();
      expect(body['snsLinks'], ['https://example.com/contact']);
      expect(body['photos'], [
        'https://img.test/b.jpg',
        'https://img.test/a.jpg',
      ]);
      expect(body['videos'], [
        'https://youtube.com/watch?v=b&t=42',
        'https://youtu.be/a?si=x%2By',
      ]);
      await repository.updateProfile(3, form);
      final cleared = service.updates.last.toJson();
      expect(cleared['snsLinks'], isEmpty);
      expect(cleared['photos'], isEmpty);
      expect(cleared['videos'], isEmpty);
    });

    test('조회 응답의 코드로 수정 화면 값을 채운다 (영상도 그대로 담는다)', () async {
      final (repository, _) = _repository(
        profile: _dto(
          genreCodes: ['ROCK', 'ETC'],
          genreCustomName: '시티팝',
          districtCodes: ['11440'],
          snsLinks: ['https://instagram.com/dawn3'],
        ),
      );

      final form = (await repository.fetchForm(3))!;

      expect(form.genreCodes, ['ROCK', 'ETC']);
      expect(form.genreCustomName, '시티팝');
      expect(form.positionCodes, ['VOCAL']);
      expect(form.careerLevel, 'Y1_TO_3');
      expect(form.regionCode, 'SEOUL');
      expect(form.districtCodes, ['11440']);
      expect(form.introduction, '  홍대 밴드  ');
      expect(form.snsUrls, ['https://instagram.com/dawn3']);
      expect(form.photoUrls, ['https://img.test/1.jpg']);
      expect(form.videoUrls, ['https://youtu.be/x']);
    });

    test('팀원이 아니거나 없는 밴드면 고칠 값이 없다(null)', () async {
      final (other, _) = _repository(profile: _dto(isMyBand: false));
      final (gone, _) = _repository(
        error: const ApiException(statusCode: 404, code: 'BAND_004'),
      );

      expect(await other.fetchForm(3), isNull);
      expect(await gone.fetchForm(3), isNull);
    });

    test('저장하면 true, 없는 밴드·팀원 아님은 false다', () async {
      final (repository, service) = _repository(profile: _dto());

      expect(await repository.updateProfile(3, form), isTrue);
      expect(service.updates.single.name, '새벽세시');

      for (final code in ['BAND_004', 'AUTH_005']) {
        service.updateError = ApiException(statusCode: 403, code: code);
        expect(await repository.updateProfile(3, form), isFalse);
      }
    });

    test('형식 오류는 invalidInput, 연결 실패는 network 실패다', () async {
      final (repository, service) = _repository(profile: _dto());

      service.updateError = const ApiException(
        statusCode: 400,
        code: 'COMMON_004',
      );
      await expectLater(
        repository.updateProfile(3, form),
        throwsA(
          isA<BandFailure>().having(
            (f) => f.reason,
            'reason',
            BandFailureReason.invalidInput,
          ),
        ),
      );

      service.updateError = const NetworkException();
      await expectLater(
        repository.updateProfile(3, form),
        throwsA(
          isA<BandFailure>().having(
            (f) => f.reason,
            'reason',
            BandFailureReason.network,
          ),
        ),
      );
    });
  });
}
