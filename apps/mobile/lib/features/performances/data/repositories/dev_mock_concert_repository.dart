import '../../models/concert_detail.dart';
import '../../models/concert_status.dart';
import '../../models/concert_update.dart';
import 'concert_edit_repository.dart';
import 'concert_repository.dart';
import 'fake_concert_edit_repository.dart';
import 'fake_concert_repository.dart';

/// dev flavor + `--dart-define=MOCK_CONCERT=true`에서 [mock] 공연 하나를 메모리로 조회·수정한다.
/// 다른 공연 ID의 조회·수정은 서버 저장소로 보낸다.
///
/// 앱에서 만든 공연은 아직 서버로 가지 않고(로컬 생성) 내 공연 목록 API도 없어, 모집 공고 흐름을
/// 눌러 볼 공연이 없다. 이 공연은 내가 주최 대표자이고 공고가 없는 상태로 시작한다.
/// 공고 작성·마감·삭제는 `DevMockRecruitPostRepository`가 [setRecruitment]로 반영한다.
/// 기본 dev·prod에는 등록하지 않는다 (`app/di.dart`).
class DevMockConcertRepository
    implements ConcertRepository, ConcertEditRepository {
  DevMockConcertRepository(this._remote, this._remoteEdits);

  final ConcertRepository _remote;
  final ConcertEditRepository _remoteEdits;

  /// 합성 ID. 다른 메모리 예시(99000x)와 겹치지 않게 둔다.
  static const mockConcertId = 990100;

  ConcertDetail _mock = FakeConcertRepository.sample.copyWith(
    concertId: mockConcertId,
    title: '[목업] 새벽세시 합동공연',
    performDate: '2027-03-20',
    startTime: '19:00:00',
    endTime: '21:30:00',
    status: ConcertStatus.preparing,
    myPermissions: const ConcertPermissions(
      isHostLeader: true,
      isTeamLeader: true,
    ),
    recruitment: null,
  );

  ConcertDetail get mock => _mock;

  /// 목업 공연의 모집 현황을 바꾼다. null이면 공고가 없는 상태다.
  void setRecruitment(ConcertRecruitment? recruitment) =>
      _mock = _mock.copyWith(recruitment: recruitment);

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async =>
      concertId == mockConcertId ? _mock : _remote.fetchDetail(concertId);

  @override
  Future<void> update(int concertId, ConcertUpdate update) async {
    if (concertId != mockConcertId) {
      return _remoteEdits.update(concertId, update);
    }
    _mock = FakeConcertEditRepository.applyUpdate(_mock, update);
  }
}
