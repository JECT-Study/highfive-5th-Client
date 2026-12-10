import 'package:json_annotation/json_annotation.dart';

import '../../models/profile_draft.dart';

part 'my_info_dto.g.dart';

/// `GET /api/v1/users/me` 응답의 `data` (docs/api/profile.md "내 정보 조회").
/// 저장된 개인 프로필로 온보딩 프로필 화면을 다시 채우는 데 쓰는 값만 읽는다.
@JsonSerializable(createToJson: false)
class MyInfoDto {
  const MyInfoDto({
    required this.nickname,
    required this.profileImageUrl,
    required this.genreCodes,
    required this.genreCustomName,
    required this.positionCodes,
    required this.positionCustomName,
  });

  factory MyInfoDto.fromJson(Map<String, dynamic> json) =>
      _$MyInfoDtoFromJson(json);

  /// 프로필을 만들기 전에는 null.
  final String? nickname;

  /// 없으면 null (기본 이미지).
  final String? profileImageUrl;

  /// 프로필을 만들기 전에는 빈 배열.
  final List<String> genreCodes;
  final String? genreCustomName;
  final List<String> positionCodes;
  final String? positionCustomName;

  /// 저장된 프로필. 아직 만들지 않았으면 null.
  ProfileDraft? toModel() {
    final nickname = this.nickname;
    if (nickname == null) return null;
    return ProfileDraft(
      nickname: nickname,
      genreCodes: genreCodes,
      genreCustomName: genreCustomName,
      positionCodes: positionCodes,
      positionCustomName: positionCustomName,
      profileImageUrl: profileImageUrl,
    );
  }
}
