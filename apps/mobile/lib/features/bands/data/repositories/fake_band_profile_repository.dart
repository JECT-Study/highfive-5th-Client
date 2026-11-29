import '../../models/band_profile.dart';
import 'band_profile_repository.dart';

/// 명세 없음: 밴드 프로필 API가 아직 없어(docs/api/band-profile.md) 메모리 목록으로 흉내 낸다.
/// 네트워크·세션·저장소를 쓰지 않는다. 목록에 없는 밴드는 null(찾을 수 없음)이다.
class FakeBandProfileRepository implements BandProfileRepository {
  FakeBandProfileRepository({Map<int, BandProfile> profiles = devProfiles})
    : _profiles = Map.unmodifiable(profiles);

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

  @override
  Future<BandProfile?> fetchProfile(int bandId) async => _profiles[bandId];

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
}
