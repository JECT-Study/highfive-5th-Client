import 'package:dio/dio.dart';

import '../../models/concert_genre.dart';
import '../../models/host_band.dart';
import '../dto/my_band_summary_dto.dart';
import '../services/host_band_service.dart';

/// 내가 대표자인 밴드 목록. 공연을 만들 때 주최 밴드를 고르는 데 쓴다.
abstract interface class HostBandRepository {
  Future<List<HostBand>> fetchHostBands();
}

/// 세션에서 실제 조회한 객체만 생성 요청에 사용할 수 있다.
class RemoteHostBandRepository implements HostBandRepository {
  RemoteHostBandRepository(this._service);

  final HostBandService _service;
  CancelToken _session = CancelToken();
  Map<int, HostBand> _leaders = {};
  Future<List<HostBand>>? _pending;

  bool confirms(HostBand band) => identical(_leaders[band.id], band);

  void clearSession() {
    _session.cancel();
    _session = CancelToken();
    _leaders = {};
    _pending = null;
  }

  @override
  Future<List<HostBand>> fetchHostBands() => _pending ??= _fetch(_session);

  Future<List<HostBand>> _fetch(CancelToken session) async {
    try {
      final bands = await _service.fetchMyBands(session);
      if (session.cancelError case final cancellation?) throw cancellation;
      final leaders = <int, HostBand>{};
      for (final band in bands.where(
        (band) => band.role == MyBandRole.leader,
      )) {
        final existing = _leaders[band.bandId];
        leaders[band.bandId] = existing != null && existing.name == band.name
            ? existing
            : HostBand.authenticated(id: band.bandId, name: band.name);
      }
      _leaders = leaders;
      return List.unmodifiable(leaders.values);
    } finally {
      if (identical(session, _session)) _pending = null;
    }
  }
}

/// 명시적으로 선택한 개발용 공연 목업 목록.
class FakeHostBandRepository implements HostBandRepository {
  const FakeHostBandRepository({this.bands = devBands});

  /// dev 서버 임시 밴드 범위(1~5) 안의 ID와 Figma(2216:138580) 예시 이름·장르·팀원 수.
  /// 계정과 관계없이 같은 목록이며 명시적인 dev 목업에서 로컬 생성 구현하고만 짝지어 쓴다.
  static const devBands = [
    HostBand(
      id: 1,
      name: '소음공장',
      genres: [ConcertGenre.rock, ConcertGenre.indie],
      memberCount: 4,
    ),
    HostBand(
      id: 2,
      name: '대학밴드',
      genres: [ConcertGenre.pop, ConcertGenre.jazz],
      memberCount: 3,
    ),
  ];

  final List<HostBand> bands;

  @override
  Future<List<HostBand>> fetchHostBands() async => bands;
}
