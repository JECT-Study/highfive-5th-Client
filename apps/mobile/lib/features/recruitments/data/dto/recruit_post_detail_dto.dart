import 'package:json_annotation/json_annotation.dart';

import '../../../performances/models/concert_genre_label.dart';
import '../../models/recruit_post_detail.dart';
import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_editable.dart';
import '../../models/recruit_post_options.dart';

part 'recruit_post_detail_dto.g.dart';

/// 공고 GET 응답의 `data` (`RecruitPostDetailResponse`). 수정 화면([toModel])과 상세 화면([toDetail])이 같이 쓴다.
@JsonSerializable(createToJson: false)
class RecruitPostDetailDto {
  const RecruitPostDetailDto({
    required this.recruitPostId,
    required this.status,
    required this.deadline,
    required this.wantedCareerLevel,
    required this.teamTypes,
    required this.description,
    required this.concert,
    this.joinedTeamCount = 0,
    this.recruitTeamCount = 0,
    this.teams = const [],
    this.isFavorite = false,
    this.isMine = false,
    this.canInquire = false,
  });

  factory RecruitPostDetailDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostDetailDtoFromJson(json);

  final int recruitPostId;

  /// `RECRUITING` / `CLOSED`.
  final String status;

  /// `yyyy-MM-dd`.
  final String deadline;
  final String wantedCareerLevel;
  final List<String> teamTypes;
  final String description;
  final RecruitPostConcertDto concert;

  /// 합류한 팀 수(주최 팀 제외).
  @JsonKey(defaultValue: 0)
  final int joinedTeamCount;

  /// 모집 팀 수(주최 팀 제외).
  @JsonKey(defaultValue: 0)
  final int recruitTeamCount;

  /// 주최 팀 + 합류한 팀. 라인업 순서.
  @JsonKey(defaultValue: <RecruitPostTeamDto>[])
  final List<RecruitPostTeamDto> teams;

  @JsonKey(defaultValue: false)
  final bool isFavorite;

  /// 내가 주최 대표자인 공고. 서버는 아직 항상 false.
  @JsonKey(defaultValue: false)
  final bool isMine;

  /// 문의하기 활성. 값이 없으면 막아 둔다.
  @JsonKey(defaultValue: false)
  final bool canInquire;

  bool get _closed => status != 'RECRUITING';

  /// 앱이 모르는 코드는 빼고, 날짜 형식이 다르면 비워 둬 다시 고르게 한다.
  RecruitPostEditable toModel() => RecruitPostEditable(
    recruitPostId: recruitPostId,
    closed: _closed,
    draft: RecruitPostDraft(
      careerLevel: _careerLevel,
      teamTypes: _teamTypes.toSet(),
      deadline: _date(deadline),
      description: description,
    ),
    performDate: _date(concert.performDate),
  );

  /// 상세 화면 값. 앱이 모르는 코드(연주 기간·팀 유형·장르)는 추측하지 않고 뺀다.
  RecruitPostDetail toDetail() => RecruitPostDetail(
    recruitPostId: recruitPostId,
    closed: _closed,
    deadline: deadline,
    careerLevel: _careerLevel,
    teamTypes: _teamTypes,
    description: description,
    joinedTeamCount: joinedTeamCount,
    recruitTeamCount: recruitTeamCount,
    concert: concert.toModel(),
    teams: [for (final team in teams) team.toModel()],
    favorite: isFavorite,
    mine: isMine,
    canInquire: canInquire && !_closed,
  );

  RecruitCareerLevel? get _careerLevel => RecruitCareerLevel.values
      .where((level) => level.code == wantedCareerLevel)
      .firstOrNull;

  /// 서버 순서를 따른다.
  List<RecruitTeamType> get _teamTypes => [
    for (final code in teamTypes)
      ?RecruitTeamType.values.where((type) => type.code == code).firstOrNull,
  ];

  static DateTime? _date(String? value) =>
      value != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)
      ? DateTime.tryParse(value)
      : null;
}

/// 공고 GET의 `concert` (`ConcertInfo`). 정해지지 않은 값은 null로 온다.
@JsonSerializable(createToJson: false)
class RecruitPostConcertDto {
  const RecruitPostConcertDto({
    required this.concertId,
    this.title = '',
    this.genres = const [],
    this.performDate,
    this.startTime,
    this.endTime,
    this.place,
    this.address,
    this.region,
    this.rentalFee,
    this.posterImageUrl,
  });

  factory RecruitPostConcertDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostConcertDtoFromJson(json);

  final int concertId;
  @JsonKey(defaultValue: '')
  final String title;
  @JsonKey(defaultValue: <String>[])
  final List<String> genres;

  /// `yyyy-MM-dd`. 미정이면 null.
  final String? performDate;

  /// `HH:mm:ss`.
  final String? startTime;
  final String? endTime;
  final String? place;
  final String? address;
  final String? region;
  final int? rentalFee;
  final String? posterImageUrl;

  RecruitPostConcert toModel() => RecruitPostConcert(
    concertId: concertId,
    title: title,
    genres: genres.map(concertGenreLabel).nonNulls.toList(),
    performDate: performDate,
    startTime: startTime,
    endTime: endTime,
    place: _text(place),
    address: _text(address),
    region: _text(region),
    rentalFee: rentalFee,
    posterImageUrl: _text(posterImageUrl),
  );
}

/// 참여 밴드 하나 (`TeamInfo`). `setlist`는 서버가 아직 비워 보내 읽지 않는다.
@JsonSerializable(createToJson: false)
class RecruitPostTeamDto {
  const RecruitPostTeamDto({required this.isHost, required this.band});

  factory RecruitPostTeamDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostTeamDtoFromJson(json);

  @JsonKey(defaultValue: false)
  final bool isHost;
  final RecruitPostBandDto band;

  RecruitPostTeam toModel() => RecruitPostTeam(
    bandId: band.bandId,
    name: band.name,
    host: isHost,
    profileImageUrl: _text(band.profileImageUrl),
  );
}

/// `TeamInfo.band` (`BandInfo`) 중 화면이 쓰는 값.
@JsonSerializable(createToJson: false)
class RecruitPostBandDto {
  const RecruitPostBandDto({
    required this.bandId,
    required this.name,
    this.profileImageUrl,
  });

  factory RecruitPostBandDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostBandDtoFromJson(json);

  final int bandId;
  final String name;
  final String? profileImageUrl;
}

/// 빈 글자는 값이 없는 것으로 본다.
String? _text(String? value) =>
    value == null || value.trim().isEmpty ? null : value;
