import 'package:dio/dio.dart';

import '../../models/my_band_membership.dart';
import '../dto/my_band_summary_dto.dart';
import '../services/host_band_service.dart';

/// 내 소속 전체를 조회한다. 일반 팀원으로 참여한 밴드도 내 밴드 판정에 쓴다.
class MyBandMembershipRepository {
  MyBandMembershipRepository(this._service);

  final HostBandService _service;
  final _session = CancelToken();

  Future<List<MyBandMembership>> fetch() async {
    final bands = await _service.fetchMyBands(_session);
    if (bands.map((band) => band.bandId).toSet().length != bands.length) {
      throw const FormatException('소속 밴드 정보가 중복되었습니다.');
    }
    return [
      for (final band in bands)
        MyBandMembership(
          bandId: band.bandId,
          name: band.name,
          isLeader: band.role == MyBandRole.leader,
        ),
    ];
  }

  void dispose() => _session.cancel();
}
