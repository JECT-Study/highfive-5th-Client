import 'package:freezed_annotation/freezed_annotation.dart';

part 'band_profile.freezed.dart';

/// 밴드 프로필 화면(기능명세서 6)에 보일 값.
///
/// `GET /api/v1/bands/{bandId}`(docs/api/band-profile.md)를 화면에 보일 글자로 바꾼 값이다.
/// 장르·연주 기간·지역·포지션은 저장소가 코드를 표시 이름으로 바꿔 담는다.
/// [BandProfile.concerts]는 `GET /api/v1/bands/{bandId}/concerts`에서 함께 읽는다. 없으면 섹션이 숨는다.
@freezed
abstract class BandProfile with _$BandProfile {
  const factory BandProfile({
    required int bandId,
    required String name,
    String? profileImageUrl,
    @Default(<String>[]) List<String> genres,

    /// 연주 기간(수준). 예: `1~3년 연주`.
    String? careerLevel,
    String? region,
    @Default('') String intro,

    /// 현재 계정이 이 밴드의 팀원인지. 서버가 판단한 값만 쓰고 팀원 목록으로 추정하지 않는다.
    required bool isMyBand,

    /// 현재 계정이 이 밴드의 대표자인지 (서버 `myRole`). 대표자만 팀원 관리(위임·내보내기) 메뉴를 본다.
    @Default(false) bool amLeader,

    /// 합류 코드. 팀원에게만 내려오고 다른 팀에는 null이다.
    String? inviteCode,
    @Default(<BandMedia>[]) List<BandMedia> media,
    @Default(<BandConcert>[]) List<BandConcert> concerts,
    @Default(<BandMember>[]) List<BandMember> members,
    @Default(<BandSnsLink>[]) List<BandSnsLink> snsLinks,
  }) = _BandProfile;
}

/// 사진은 올린 이미지 주소, 영상은 파일 없이 등록한 링크다(비고).
@freezed
sealed class BandMedia with _$BandMedia {
  const factory BandMedia.photo({required String imageUrl}) = BandPhoto;
  const factory BandMedia.video({required String url, String? thumbnailUrl}) =
      BandVideo;
}

/// `우리 밴드 공연` 카드 한 장. 날짜·시간은 시간대 없는 서버 문자열을 그대로 보존한다.
/// 날짜·시간이 미정이면 null이다.
@freezed
abstract class BandConcert with _$BandConcert {
  const factory BandConcert({
    required int concertId,
    required String title,
    String? posterImageUrl,
    String? performDate,
    String? startTime,
    String? region,

    /// 공연에 참여하는 팀 수 (`· 3팀`). 모르면 숨긴다.
    int? teamCount,

    /// 이 밴드가 주최 팀인지 (`주최` 배지).
    required bool isHost,
    required BandConcertTicketStatus ticketStatus,
  }) = _BandConcert;
}

/// 카드의 티켓 태그. [closed]는 태그를 달지 않는다 (마감·모르는 상태는 시안에 없다).
enum BandConcertTicketStatus { beforeSale, onSale, closed }

@freezed
abstract class BandMember with _$BandMember {
  const factory BandMember({
    required int userId,
    required String nickname,
    String? profileImageUrl,
    @Default(<String>[]) List<String> positions,

    /// 대표자 배지.
    required bool isLeader,
  }) = _BandMember;
}

/// SNS 칩 하나. [label]은 칩에 보이는 글자(예: `@soeumgongjang`), [url]은 누르면 여는 주소다.
@freezed
abstract class BandSnsLink with _$BandSnsLink {
  const factory BandSnsLink({required String label, required String url}) =
      _BandSnsLink;
}

/// 마이페이지 `내 밴드`(2216:138534) 한 칸: 사진과 이름. 누르면 [bandId]의 프로필을 연다.
typedef MyBand = ({int bandId, String name, String? profileImageUrl});
