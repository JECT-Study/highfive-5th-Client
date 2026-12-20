import 'package:dio/dio.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/session_concert_management_repository.dart';
import 'package:highfive/features/performances/data/services/concert_management_service.dart';

import 'concert_http_adapter.dart';

/// 실제 세션·권한·판매 상태 검사를 거치고 HTTP 전송만 메모리 응답으로 대체한다.
class TestConcertDeleteRepository extends SessionConcertManagementRepository {
  TestConcertDeleteRepository(
    ConcertRepository details,
    ConcertParticipantsRepository participants,
  ) : this._(
        FakeConcertManagementRepository(details, participants),
        Dio(BaseOptions(baseUrl: 'https://concert.test'))
          ..httpClientAdapter = ConcertHttpAdapter((_) => concertResponse({})),
      );

  TestConcertDeleteRepository._(this._server, this.http)
    : super(_server, _server, ConcertManagementService(http));

  final FakeConcertManagementRepository _server;
  final Dio http;

  @override
  Future<void> deleteConcert(int concertId) async {
    await super.deleteConcert(concertId);
    await _server.deleteConcert(concertId);
  }

  @override
  Future<void> removeBand(int concertId, int bandId) async {
    await super.removeBand(concertId, bandId);
    await _server.removeBand(concertId, bandId);
  }

  @override
  void endSession() {
    super.endSession();
    _server.endSession();
    http.close(force: true);
  }
}
