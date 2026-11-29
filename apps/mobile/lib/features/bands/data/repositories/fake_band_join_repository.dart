import '../../models/band_failure.dart';
import '../../models/band_invite.dart';
import 'band_join_repository.dart';

/// 명세 없음: 합류 API가 아직 없어(docs/api/band-join.md) 메모리 목록으로 흉내 낸다.
/// 네트워크·세션·저장소를 쓰지 않는다. 합류한 코드는 기억해 두고 다시 넣으면 `alreadyMember`다.
class FakeBandJoinRepository implements BandJoinRepository {
  FakeBandJoinRepository({
    Map<String, BandInvite> invites = devInvites,
    Set<String> joinedCodes = devJoinedCodes,
  }) : _invites = Map.unmodifiable(invites),
       _joinedCodes = {...joinedCodes};

  /// 손으로 확인할 코드. `K7QX`는 합류 성공, `AB12`는 이미 합류한 밴드, 그 밖은 없는 코드.
  /// 소음공장은 Figma(2216:139970) 예시 그대로다.
  static const devInvites = <String, BandInvite>{
    'K7QX': (
      id: 1,
      name: '소음공장',
      profileImageUrl: null,
      leaderNickname: '김스피커',
      genreNames: ['락/인디'],
      careerLevelName: '1~3년 연주',
      introduction: '홍대에서 활동하는 4인조 락 밴드예요.',
    ),
    'AB12': (
      id: 2,
      name: '대학밴드',
      profileImageUrl: null,
      leaderNickname: '박드러머',
      genreNames: ['팝', '재즈'],
      careerLevelName: '1년 미만',
      introduction: '학교 동아리에서 시작한 밴드예요.',
    ),
  };
  static const devJoinedCodes = {'AB12'};

  final Map<String, BandInvite> _invites;
  final Set<String> _joinedCodes;

  @override
  Future<BandInvite> findByCode(String inviteCode) async => _check(inviteCode);

  @override
  Future<JoinedBand> join(String inviteCode) async {
    final invite = _check(inviteCode);
    _joinedCodes.add(inviteCode);
    return (id: invite.id, name: invite.name);
  }

  BandInvite _check(String inviteCode) {
    final invite = _invites[inviteCode];
    if (invite == null) {
      throw const BandFailure(BandFailureReason.inviteNotFound);
    }
    if (_joinedCodes.contains(inviteCode)) {
      throw const BandFailure(BandFailureReason.alreadyMember);
    }
    return invite;
  }
}
