import '../../models/band_failure.dart';
import '../../models/joined_band.dart';
import 'band_join_repository.dart';

/// 명세 없음: 합류 API를 아직 부르지 않아(docs/api/band-join.md) 메모리 목록으로 흉내 낸다.
/// 네트워크·세션·저장소를 쓰지 않는다. 합류한 코드는 기억해 두고 다시 넣으면 `alreadyMember`다.
class FakeBandJoinRepository implements BandJoinRepository {
  FakeBandJoinRepository({
    Map<String, JoinedBand> bands = devBands,
    Set<String> joinedCodes = devJoinedCodes,
  }) : _bands = Map.unmodifiable(bands),
       _joinedCodes = {...joinedCodes};

  /// 손으로 확인할 코드. `K7QX`는 합류 성공, `AB12`는 이미 합류한 밴드, 그 밖은 없는 코드.
  static const devBands = <String, JoinedBand>{
    'K7QX': (id: 1, name: '소음공장'),
    'AB12': (id: 2, name: '대학밴드'),
  };
  static const devJoinedCodes = {'AB12'};

  final Map<String, JoinedBand> _bands;
  final Set<String> _joinedCodes;

  @override
  Future<JoinedBand> join(String inviteCode) async {
    final band = _bands[inviteCode];
    if (band == null) {
      throw const BandFailure(BandFailureReason.inviteNotFound);
    }
    if (!_joinedCodes.add(inviteCode)) {
      throw const BandFailure(BandFailureReason.alreadyMember);
    }
    return band;
  }
}
