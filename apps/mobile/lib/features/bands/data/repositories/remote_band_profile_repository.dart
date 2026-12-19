import 'dart:async';

import '../../../../core/error/app_exception.dart';
import '../../models/band_draft.dart';
import '../../models/band_failure.dart';
import '../../models/band_options.dart';
import '../../models/band_profile.dart';
import '../../models/band_profile_form.dart';
import '../../models/band_rules.dart';
import '../dto/band_profile_dto.dart';
import '../services/band_profile_service.dart';
import 'band_option_labels.dart';
import 'band_profile_repository.dart';
import 'band_repository.dart';

/// 서버의 밴드 프로필(docs/api/band-profile.md)을 화면 모델로 바꾼다.
///
/// 장르·포지션·연주 기간·지역은 코드로 오므로 [BandRepository.fetchOptions]의 선택지(앱 실행 중 한 번 받음)와
/// 시·군·구 코드 목록으로 표시 이름을 붙인다. 서버 오류는 [BandFailure]로 바꿔 던진다.
class RemoteBandProfileRepository implements BandProfileRepository {
  RemoteBandProfileRepository(this._service, this._bands);

  final BandProfileService _service;
  final BandRepository _bands;

  /// 시·도 코드 → (시·군·구 코드 → 이름). 거의 바뀌지 않아 앱 실행 중 한 번 받아 둔다.
  final _districts = <String, Map<String, String>>{};

  /// 프로필과 `우리 밴드 공연`을 함께 요청한다. 둘 중 하나라도 실패하면 화면은 "다시 시도"를 보인다.
  @override
  Future<BandProfile?> fetchProfile(int bandId) async {
    try {
      final (dto, concerts) = await (
        _service.fetchProfile(bandId),
        _service.fetchConcerts(bandId),
      ).wait;
      return (await _toModel(dto)).copyWith(concerts: concerts.toModel());
    } on ParallelWaitError<
      (BandProfileDto?, BandConcertListDto?),
      (AsyncError?, AsyncError?)
    > catch (error) {
      // 둘 다 실패하면 프로필 쪽 오류를 본다.
      final failed = (error.errors.$1 ?? error.errors.$2)!;
      return switch (failed.error) {
        // 없는 밴드이거나, 읽는 사이 밴드가 없어졌다.
        ApiException(code: 'BAND_004') => null,
        final AppException cause => throw BandFailure(_reasonOf(cause), cause),
        _ => Error.throwWithStackTrace(failed.error, failed.stackTrace),
      };
    }
  }

  @override
  Future<BandProfile> delegateLeader(int bandId, int userId) =>
      _manage(() => _service.delegateLeader(bandId, userId));

  @override
  Future<BandProfile> removeMember(int bandId, int userId) =>
      _manage(() => _service.removeMember(bandId, userId));

  /// 위임·내보내기. 화면은 결과 대신 프로필을 다시 읽으므로 공연 목록은 담지 않는다.
  /// 대표자가 아님(`AUTH_005`)·이미 없는 팀원(`BAND_005`)·없는 밴드(`BAND_004`)는
  /// 화면이 프로필을 다시 읽어 서버 상태를 보이므로 따로 나누지 않는다.
  Future<BandProfile> _manage(Future<BandProfileDto> Function() call) async {
    final BandProfileDto dto;
    try {
      dto = await call();
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
    return _toModel(dto);
  }

  Future<BandProfile> _toModel(BandProfileDto dto) async {
    final options = await _bands.fetchOptions();
    return BandProfile(
      bandId: dto.bandId,
      name: dto.name,
      profileImageUrl: dto.profileImageUrl,
      genres: bandOptionLabels(
        dto.genreCodes,
        options.genres,
        BandDraft.genreCustomCode,
        dto.genreCustomName,
      ),
      careerLevel: bandCareerLevelLabel(dto.careerLevel, options.careerLevels),
      region: await _regionLabel(dto, options.regions),
      intro: dto.introduction?.trim() ?? '',
      isMyBand: dto.isMyBand,
      amLeader: dto.myRole == 'LEADER',
      inviteCode: dto.inviteCode,
      media: [
        for (final url in dto.photos) BandMedia.photo(imageUrl: url),
        for (final url in dto.videos) BandMedia.video(url: url),
      ],
      members: [
        for (final member in dto.members)
          BandMember(
            userId: member.userId,
            nickname: member.nickname ?? unknownNickname,
            profileImageUrl: member.profileImageUrl,
            positions: bandOptionLabels(
              member.positionCodes,
              options.positions,
              BandDraft.positionCustomCode,
              member.positionCustomName,
            ),
            isLeader: member.role == 'LEADER',
          ),
      ],
      snsLinks: [
        for (final url in dto.snsLinks)
          BandSnsLink(label: snsLabelOf(url), url: url),
      ],
    );
  }

  /// 조회와 같은 `GET /api/v1/bands/{bandId}`의 코드를 그대로 쓴다. 팀원이 아니면 고칠 수 없다.
  @override
  Future<BandProfileForm?> fetchForm(int bandId) async {
    final BandProfileDto dto;
    try {
      dto = await _service.fetchProfile(bandId);
    } on AppException catch (error) {
      if (error case ApiException(code: 'BAND_004')) return null;
      throw BandFailure(_reasonOf(error), error);
    }
    return dto.isMyBand ? dto.toForm() : null;
  }

  /// 없는 밴드(`BAND_004`)·팀원이 아님(`AUTH_005`)은 false. 형식 오류(`COMMON_004`)는 `invalidInput`.
  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) async {
    try {
      await _service.updateProfile(bandId, BandUpdateRequestDto.fromForm(form));
      return true;
    } on AppException catch (error) {
      if (error case ApiException(code: 'BAND_004' || 'AUTH_005')) {
        return false;
      }
      throw BandFailure(_reasonOf(error), error);
    }
  }

  @override
  Future<List<MyBand>> fetchMyBands() async {
    try {
      return (await _service.fetchMyBands()).toModel();
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 초대 카드에는 공연 이력과 장르·지역 표시 이름이 필요하지 않다.
  @override
  Future<BandInvite?> fetchInvite(int bandId) async {
    try {
      final dto = await _service.fetchProfile(bandId);
      final code = dto.inviteCode;
      if (dto.bandId != bandId ||
          !dto.isMyBand ||
          code == null ||
          !isCompleteInviteCode(code)) {
        return null;
      }
      return (code: code, memberCount: dto.members.length);
    } on AppException catch (error) {
      if (error case ApiException(code: 'BAND_004' || 'AUTH_005')) return null;
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 프로필을 만들기 전인 팀원 (서버 `nickname`이 null).
  static const unknownNickname = '알 수 없음';

  /// SNS 칩 글자. 계정 주소면 `@아이디`, 아니면 도메인, 주소가 아니면 받은 글자 그대로다.
  /// 예: `instagram.com/soeum` → `@soeum`, `youtube.com/@soeum` → `@soeum`, `blog.naver.com/x` → `blog.naver.com`.
  static String snsLabelOf(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return url;
    final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    final first = uri.pathSegments.where((s) => s.isNotEmpty).firstOrNull;
    return switch (first) {
      final handle? when handle.startsWith('@') => handle,
      final handle? when _handleHosts.contains(host) => '@$handle',
      _ => host,
    };
  }

  /// 첫 경로가 곧 계정 아이디인 서비스.
  static const _handleHosts = {'instagram.com', 'x.com', 'twitter.com'};

  /// `서울 마포구, 서대문구`. 시·군·구가 없으면 `서울`, `ALL`이면 `서울 전체`.
  Future<String?> _regionLabel(
    BandProfileDto dto,
    List<BandOption> regions,
  ) async {
    final region = bandOptionLabel(dto.regionCode, regions);
    if (region == null) return null;
    final codes = dto.districtCodes;
    if (codes.isEmpty) return region;
    if (codes.contains('ALL')) return '$region 전체';
    final names = await _districtNames(dto.regionCode!);
    final labels = [for (final code in codes) ?names[code]];
    return labels.isEmpty ? region : '$region ${labels.join(', ')}';
  }

  Future<Map<String, String>> _districtNames(String regionCode) async {
    if (_districts[regionCode] case final names?) return names;
    try {
      final codes = await _service.fetchDistricts(regionCode);
      return _districts[regionCode] = {
        for (final code in codes) code.code: code.name,
      };
    } on AppException catch (error) {
      throw BandFailure(_reasonOf(error), error);
    }
  }

  /// 서버 오류 코드 → 실패 이유. 없는 밴드(`BAND_004`)는 [fetchProfile]이 null로 바꾼다.
  static BandFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => BandFailureReason.network,
    ApiException(code: 'USER_005') => BandFailureReason.userNotFound,
    ApiException(code: 'COMMON_004') => BandFailureReason.invalidInput,
    ApiException() || UnknownApiException() => BandFailureReason.unknown,
  };
}
