import 'package:json_annotation/json_annotation.dart';

import '../../models/band_draft.dart';
import '../../models/band_profile.dart';
import '../../models/band_profile_form.dart';

part 'band_profile_dto.g.dart';

/// `GET /api/v1/bands/{bandId}` 응답의 `data` (docs/api/band-profile.md).
///
/// 장르·포지션·연주 기간·지역은 코드로 온다. 표시 이름은 저장소가 `GET /api/v1/codes`로 바꾼다.
/// 목록은 서버가 없으면 빈 배열을 준다고 했지만 빠져도 화면이 깨지지 않게 빈 목록으로 읽는다.
@JsonSerializable(createToJson: false)
class BandProfileDto {
  const BandProfileDto({
    required this.bandId,
    required this.name,
    required this.genreCodes,
    required this.genreCustomName,
    required this.positionCodes,
    required this.positionCustomName,
    required this.careerLevel,
    required this.memberCount,
    required this.regionCode,
    required this.districtCodes,
    required this.introduction,
    required this.profileImageUrl,
    required this.snsLinks,
    required this.photos,
    required this.videos,
    required this.members,
    required this.isMyBand,
    required this.inviteCode,
    this.myRole,
  });

  factory BandProfileDto.fromJson(Map<String, dynamic> json) =>
      _$BandProfileDtoFromJson(json);

  final int bandId;
  final String name;

  /// `ETC`(기타)가 있으면 [genreCustomName]에 직접 입력 값이 온다.
  @JsonKey(defaultValue: <String>[])
  final List<String> genreCodes;
  final String? genreCustomName;

  /// 밴드 편성. `CUSTOM`(직접입력)이 있으면 [positionCustomName]에 값이 온다.
  @JsonKey(defaultValue: <String>[])
  final List<String> positionCodes;
  final String? positionCustomName;

  /// `CAREER_LEVEL` 코드 (`UNDER_1Y`·`Y1_TO_3`·`OVER_3Y`).
  final String? careerLevel;

  /// 만들 때 입력한 팀원 수. 실제 합류 인원(`members`)과 다르다.
  final int? memberCount;

  /// `REGION` 코드 (시·도).
  final String? regionCode;

  /// 시·군·구 코드. `OO 전체`면 `["ALL"]`.
  @JsonKey(defaultValue: <String>[])
  final List<String> districtCodes;

  final String? introduction;
  final String? profileImageUrl;

  @JsonKey(defaultValue: <String>[])
  final List<String> snsLinks;
  @JsonKey(defaultValue: <String>[])
  final List<String> photos;
  @JsonKey(defaultValue: <String>[])
  final List<String> videos;

  /// 대표자 먼저, 그다음 합류한 순서.
  @JsonKey(defaultValue: <BandMemberDto>[])
  final List<BandMemberDto> members;

  final bool isMyBand;

  /// 팀원에게만 온다. 다른 팀이면 null.
  final String? inviteCode;

  /// 이 밴드에서 내 역할 `LEADER`·`MEMBER`. 팀원이 아니면 null.
  final String? myRole;

  /// 수정 화면을 채울 값. 필수 코드가 빠진 응답이면 null이다 (고칠 수 없는 것으로 본다).
  BandProfileForm? toForm() {
    final careerLevel = this.careerLevel;
    final regionCode = this.regionCode;
    if (careerLevel == null || regionCode == null) return null;
    return BandProfileForm(
      name: name,
      genreCodes: genreCodes,
      genreCustomName: genreCustomName,
      positionCodes: positionCodes,
      positionCustomName: positionCustomName,
      careerLevel: careerLevel,
      regionCode: regionCode,
      districtCodes: districtCodes,
      introduction: introduction ?? '',
      profileImageUrl: profileImageUrl,
      snsUrls: snsLinks,
      photoUrls: photos,
      videoUrls: videos,
    );
  }
}

/// `PUT /api/v1/bands/{bandId}` 요청 본문. 프로필을 통째로 바꾼다 (보내지 않은 목록은 지워진다).
@JsonSerializable(createFactory: false)
class BandUpdateRequestDto {
  const BandUpdateRequestDto({
    required this.name,
    required this.genreCodes,
    required this.genreCustomName,
    required this.positionCodes,
    required this.positionCustomName,
    required this.careerLevel,
    required this.regionCode,
    required this.districtCodes,
    required this.introduction,
    required this.profileImageUrl,
    required this.snsLinks,
    required this.photos,
    required this.videos,
  });

  /// 직접입력 값은 그 코드를 골랐을 때만, 글자는 앞뒤 공백을 빼고 보낸다.
  factory BandUpdateRequestDto.fromForm(BandProfileForm form) =>
      BandUpdateRequestDto(
        name: form.name.trim(),
        genreCodes: form.genreCodes,
        genreCustomName: form.genreCodes.contains(BandDraft.genreCustomCode)
            ? form.genreCustomName?.trim()
            : null,
        positionCodes: form.positionCodes,
        positionCustomName:
            form.positionCodes.contains(BandDraft.positionCustomCode)
            ? form.positionCustomName?.trim()
            : null,
        careerLevel: form.careerLevel,
        regionCode: form.regionCode,
        districtCodes: form.districtCodes,
        introduction: form.introduction.trim(),
        profileImageUrl: form.profileImageUrl,
        snsLinks: [
          for (final url in form.snsUrls)
            if (url.trim().isNotEmpty) url.trim(),
        ],
        photos: form.photoUrls,
        videos: form.videoUrls,
      );

  final String name;
  final List<String> genreCodes;
  final String? genreCustomName;
  final List<String> positionCodes;
  final String? positionCustomName;
  final String careerLevel;
  final String regionCode;
  final List<String> districtCodes;
  final String introduction;

  /// null이면 대표 사진을 지운다.
  final String? profileImageUrl;
  final List<String> snsLinks;
  final List<String> photos;
  final List<String> videos;

  Map<String, dynamic> toJson() => _$BandUpdateRequestDtoToJson(this);
}

/// [BandProfileDto.members] 한 명. 포지션은 개인 프로필의 값이다.
@JsonSerializable(createToJson: false)
class BandMemberDto {
  const BandMemberDto({
    required this.userId,
    required this.nickname,
    required this.profileImageUrl,
    required this.role,
    required this.positionCodes,
    required this.positionCustomName,
  });

  factory BandMemberDto.fromJson(Map<String, dynamic> json) =>
      _$BandMemberDtoFromJson(json);

  final int userId;

  /// 프로필을 만들기 전이면 null.
  final String? nickname;
  final String? profileImageUrl;

  /// `LEADER` 또는 `MEMBER`.
  final String role;

  @JsonKey(defaultValue: <String>[])
  final List<String> positionCodes;
  final String? positionCustomName;
}

/// `GET /api/v1/bands/{bandId}/concerts` 응답의 `data`.
/// 이 밴드가 주최·참여 중인 끝나지 않은 공연이고, 가까운 날짜 순(미정은 맨 뒤)이다.
@JsonSerializable(createToJson: false)
class BandConcertListDto {
  const BandConcertListDto({required this.concerts});

  factory BandConcertListDto.fromJson(Map<String, dynamic> json) =>
      _$BandConcertListDtoFromJson(json);

  @JsonKey(defaultValue: <BandConcertDto>[])
  final List<BandConcertDto> concerts;

  List<BandConcert> toModel() => [
    for (final concert in concerts) concert.toModel(),
  ];
}

/// [BandConcertListDto.concerts] 한 장. D-day는 앱이 [performDate]로 계산한다.
@JsonSerializable(createToJson: false)
class BandConcertDto {
  const BandConcertDto({
    required this.concertId,
    required this.title,
    required this.posterImageUrl,
    required this.performDate,
    required this.startTime,
    required this.region,
    required this.status,
    required this.isHost,
    required this.teamCount,
  });

  factory BandConcertDto.fromJson(Map<String, dynamic> json) =>
      _$BandConcertDtoFromJson(json);

  final int concertId;
  final String title;
  final String? posterImageUrl;

  /// `2026-12-20`. 미정이면 null.
  final String? performDate;

  /// `19:00:00`. 미정이면 null.
  final String? startTime;
  final String? region;

  /// `PREPARING`(준비 중)·`SELLING`(티켓 판매 중)·`ENDED`.
  final String status;
  final bool isHost;

  /// 주최 팀을 포함한 참여 팀 수.
  final int? teamCount;

  BandConcert toModel() => BandConcert(
    concertId: concertId,
    title: title,
    posterImageUrl: posterImageUrl,
    performDate: performDate,
    startTime: startTime,
    region: region,
    teamCount: teamCount,
    isHost: isHost,
    // 내 공연 목록과 같다: 준비 중은 '티켓 전', 그 밖의 상태는 태그가 없다.
    ticketStatus: switch (status) {
      'SELLING' => BandConcertTicketStatus.onSale,
      'PREPARING' => BandConcertTicketStatus.beforeSale,
      _ => BandConcertTicketStatus.closed,
    },
  );
}

/// `GET /api/v1/users/me/bands` 응답의 `data`. 합류한 순서다.
@JsonSerializable(createToJson: false)
class MyBandListDto {
  const MyBandListDto({required this.bands});

  factory MyBandListDto.fromJson(Map<String, dynamic> json) =>
      _$MyBandListDtoFromJson(json);

  @JsonKey(defaultValue: <MyBandDto>[])
  final List<MyBandDto> bands;

  List<MyBand> toModel() => [for (final band in bands) band.toModel()];
}

/// [MyBandListDto.bands] 한 칸. 역할·방 코드도 오지만 마이페이지 `내 밴드`는 사진과 이름만 쓴다.
@JsonSerializable(createToJson: false)
class MyBandDto {
  const MyBandDto({
    required this.bandId,
    required this.name,
    required this.profileImageUrl,
  });

  factory MyBandDto.fromJson(Map<String, dynamic> json) =>
      _$MyBandDtoFromJson(json);

  final int bandId;
  final String name;
  final String? profileImageUrl;

  MyBand toModel() =>
      (bandId: bandId, name: name, profileImageUrl: profileImageUrl);
}
