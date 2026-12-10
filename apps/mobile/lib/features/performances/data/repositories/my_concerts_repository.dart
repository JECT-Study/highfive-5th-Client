import '../../models/my_concert.dart';
import '../services/my_concerts_service.dart';

export '../../models/my_concert.dart' show MyConcertType;

typedef MyConcertPage = ({List<MyConcert> items, bool hasNext});

abstract interface class MyConcertsRepository {
  /// 서버가 분류·정렬한 내 공연 목록. 각 목록의 페이지는 1부터 시작한다.
  Future<MyConcertPage> fetchPage(MyConcertType type, {required int page});
}

class RemoteMyConcertsRepository implements MyConcertsRepository {
  RemoteMyConcertsRepository(this._service, {required this.loadRegionNames});

  final MyConcertsService _service;
  final Future<Map<String, String>> Function() loadRegionNames;

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    final result = await _service.fetchPage(type: type.code, page: page);
    final regionNames = result.content.any((concert) => concert.needsRegionName)
        ? await _regionNames()
        : const <String, String>{};
    return (
      items: [
        for (final concert in result.content) concert.toModel(regionNames),
      ],
      hasNext: result.hasNext,
    );
  }

  Future<Map<String, String>> _regionNames() async {
    try {
      return await loadRegionNames();
    } on Exception {
      // 지역 이름 조회 실패로 이미 받은 공연 목록까지 숨기지 않는다.
      return const {};
    }
  }
}
