import '../../models/my_concert.dart';
import '../services/my_concerts_service.dart';

export '../../models/my_concert.dart' show MyConcertType;

typedef MyConcertPage = ({List<MyConcert> items, bool hasNext});

abstract interface class MyConcertsRepository {
  /// 서버가 분류·정렬한 내 공연 목록. 각 목록의 페이지는 1부터 시작한다.
  Future<MyConcertPage> fetchPage(MyConcertType type, {required int page});
}

class RemoteMyConcertsRepository implements MyConcertsRepository {
  RemoteMyConcertsRepository(this._service);

  final MyConcertsService _service;

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    final result = await _service.fetchPage(type: type.code, page: page);
    return (
      items: [for (final concert in result.content) concert.toModel()],
      hasNext: result.hasNext,
    );
  }
}
