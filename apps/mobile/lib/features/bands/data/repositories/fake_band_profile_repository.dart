import '../../models/band_failure.dart';
import '../../models/band_profile.dart';
import '../../models/band_profile_form.dart';
import '../../models/band_rules.dart';
import 'band_profile_repository.dart';

/// 테스트·화면 확인용 메모리 저장소. 앱은 `RemoteBandProfileRepository`를 쓴다.
/// 네트워크·세션·저장소를 쓰지 않는다. 목록에 없는 밴드는 null(찾을 수 없음)이다.
/// 위임·내보내기·수정은 이 저장소 안의 예시만 바꾼다. 수정 화면 값은 [forms]로 넣는다.
class FakeBandProfileRepository implements BandProfileRepository {
  FakeBandProfileRepository({
    Map<int, BandProfile> profiles = devProfiles,
    Map<int, BandProfileForm> forms = const {},
  }) : _profiles = Map.of(profiles),
       _forms = Map.of(forms);

  /// 손으로 확인할 밴드. ID는 공연 fake와 맞췄다(주최 밴드 3, 다른 팀 9001).
  /// 3은 Figma `내 밴드`(2216:137727), 4는 팀원 없음(2216:137806), 9001은 `밴드 프로필`(2217:124048) 예시다.
  static const devProfiles = <int, BandProfile>{
    3: BandProfile(
      bandId: 3,
      name: '새벽세시',
      genres: ['록', '인디'],
      careerLevel: '1~3년 연주',
      region: '서울 마포구',
      intro: '홍대에서 활동하는 4인조 락 밴드예요.\n자작곡 위주로 공연하고 있어요.',
      isMyBand: true,
      amLeader: true,
      inviteCode: 'K7QX',
      concerts: [_hostConcert, _guestConcert],
      members: [
        BandMember(
          userId: 1,
          nickname: '김민지',
          positions: ['보컬'],
          isLeader: true,
        ),
        BandMember(
          userId: 2,
          nickname: '조하은',
          positions: ['베이스'],
          isLeader: false,
        ),
        BandMember(
          userId: 3,
          nickname: '임선우',
          positions: ['기타'],
          isLeader: false,
        ),
        BandMember(
          userId: 4,
          nickname: '코코',
          positions: ['키보드'],
          isLeader: false,
        ),
      ],
      snsLinks: _snsLinks,
    ),
    4: BandProfile(
      bandId: 4,
      name: '롹롹',
      genres: ['록', '인디'],
      careerLevel: '1~3년 연주',
      region: '서울 마포구',
      intro: '홍대에서 활동하는 4인조 락 밴드예요.\n자작곡 위주로 공연하고 있어요.',
      isMyBand: true,
      inviteCode: 'R0CK',
      concerts: [_hostConcert, _guestConcert],
      members: [
        BandMember(
          userId: 2,
          nickname: '조하은',
          positions: ['베이스'],
          isLeader: true,
        ),
      ],
      snsLinks: _snsLinks,
    ),
    9001: BandProfile(
      bandId: 9001,
      name: '오프비트',
      genres: ['락'],
      careerLevel: '3년 이상 연주',
      region: '서울 서대문구',
      intro: '홍대에서 활동하는 4인조 락 밴드예요.\n자작곡 위주로 공연하고 있어요.',
      isMyBand: false,
      media: [
        BandMedia.photo(imageUrl: 'https://example.com/offbeat/1.jpg'),
        BandMedia.video(url: 'https://example.com/offbeat/live'),
        BandMedia.photo(imageUrl: 'https://example.com/offbeat/2.jpg'),
        BandMedia.photo(imageUrl: 'https://example.com/offbeat/3.jpg'),
        BandMedia.photo(imageUrl: 'https://example.com/offbeat/4.jpg'),
      ],
      concerts: [_hostConcert, _guestConcert],
      members: [
        BandMember(
          userId: 11,
          nickname: '김민지',
          positions: ['보컬'],
          isLeader: true,
        ),
        BandMember(
          userId: 12,
          nickname: '조하은',
          positions: ['베이스'],
          isLeader: false,
        ),
        BandMember(
          userId: 13,
          nickname: '임선우',
          positions: ['기타'],
          isLeader: false,
        ),
        BandMember(
          userId: 14,
          nickname: '코코',
          positions: ['키보드'],
          isLeader: false,
        ),
      ],
      snsLinks: _snsLinks,
    ),
  };

  static const _hostConcert = BandConcert(
    concertId: 12,
    title: '소음공장 합동공연',
    performDate: '2026-12-19',
    startTime: '19:00',
    region: '서울 마포구',
    teamCount: 3,
    isHost: true,
    ticketStatus: BandConcertTicketStatus.onSale,
  );

  static const _guestConcert = BandConcert(
    concertId: 13,
    title: '홍대 인디 나잇',
    performDate: '2027-01-12',
    region: '서울 마포구',
    teamCount: 1,
    isHost: false,
    ticketStatus: BandConcertTicketStatus.beforeSale,
  );

  static const _snsLinks = [
    BandSnsLink(label: '@soeumgongjang', url: 'https://example.com/instagram'),
    BandSnsLink(label: 'YouTube 소음공장', url: 'https://example.com/youtube'),
  ];

  final Map<int, BandProfile> _profiles;
  final Map<int, BandProfileForm> _forms;

  @override
  Future<BandProfile?> fetchProfile(int bandId) async => _profiles[bandId];

  /// 서버처럼 고른 팀원이 대표자가 되고 나는 팀원이 된다.
  @override
  Future<BandProfile> delegateLeader(int bandId, int userId) async {
    final profile = _managed(bandId, userId);
    return _profiles[bandId] = profile.copyWith(
      amLeader: false,
      members: [
        for (final member in profile.members)
          member.copyWith(isLeader: member.userId == userId),
      ],
    );
  }

  @override
  Future<BandProfile> removeMember(int bandId, int userId) async {
    final profile = _managed(bandId, userId);
    return _profiles[bandId] = profile.copyWith(
      members: [
        for (final member in profile.members)
          if (member.userId != userId) member,
      ],
    );
  }

  /// 내가 대표자이고 [userId]가 대표자가 아닌 팀원이어야 한다 (서버 `AUTH_005`·`BAND_005`).
  BandProfile _managed(int bandId, int userId) {
    final profile = _profiles[bandId];
    final target = profile?.members
        .where((m) => m.userId == userId)
        .firstOrNull;
    if (profile == null ||
        !profile.amLeader ||
        target == null ||
        target.isLeader) {
      throw const BandFailure(BandFailureReason.unknown);
    }
    return profile;
  }

  /// 샘플 중 `isMyBand`인 밴드. 밴드 목록 API도 없어 프로필 샘플에서 뽑는다.
  @override
  Future<List<MyBand>> fetchMyBands() async => [
    for (final profile in _profiles.values)
      if (profile.isMyBand)
        (
          bandId: profile.bandId,
          name: profile.name,
          profileImageUrl: profile.profileImageUrl,
        ),
  ];

  @override
  Future<BandInvite?> fetchInvite(int bandId) async {
    final profile = _profiles[bandId];
    final code = profile?.inviteCode;
    if (profile == null ||
        profile.bandId != bandId ||
        !profile.isMyBand ||
        code == null ||
        !isCompleteInviteCode(code)) {
      return null;
    }
    return (code: code, memberCount: profile.members.length);
  }

  /// 팀원인 밴드만 [forms]의 값을 준다.
  @override
  Future<BandProfileForm?> fetchForm(int bandId) async {
    if (_profiles[bandId]?.isMyBand != true) return null;
    return _forms[bandId];
  }

  /// 저장하면 프로필 화면에도 보이게 이름·소개·대표 사진·SNS·사진·영상을 바꾼다.
  /// 장르·연주 기간·지역은 코드를 표시 이름으로 바꿀 목록이 없어 프로필에는 그대로 둔다.
  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) async {
    final profile = _profiles[bandId];
    if (profile == null || !profile.isMyBand) return false;
    _forms[bandId] = form;
    _profiles[bandId] = profile.copyWith(
      name: form.name,
      intro: form.introduction,
      profileImageUrl: form.profileImageUrl,
      media: [
        for (final url in form.photoUrls) BandMedia.photo(imageUrl: url),
        for (final url in form.videoUrls) BandMedia.video(url: url),
      ],
      snsLinks: [
        for (final url in form.snsUrls) BandSnsLink(label: url, url: url),
      ],
    );
    return true;
  }
}
