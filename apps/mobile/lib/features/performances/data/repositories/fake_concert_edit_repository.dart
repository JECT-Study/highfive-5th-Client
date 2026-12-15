import '../../../../core/error/app_exception.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_edit_failure.dart';
import '../../models/concert_edit_form.dart';
import '../../models/concert_status.dart';
import '../../models/concert_update.dart';
import 'concert_edit_repository.dart';
import 'fake_concert_repository.dart';

/// 네트워크 없이 조회·수정을 함께 검증하는 메모리 구현.
///
/// [FakeConcertRepository]의 상세 위에 저장한 값을 덧씌워, 저장한 뒤 상세를 다시 읽으면
/// 바뀐 값과 1 올라간 version이 보인다. 테스트에서는 조회·수정 양쪽에 같은 객체를 주입한다.
class FakeConcertEditRepository extends FakeConcertRepository
    implements ConcertEditRepository {
  FakeConcertEditRepository({super.concerts, super.forbiddenConcertIds});

  final _saved = <int, ConcertDetail>{};

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async =>
      _saved[concertId] ?? await super.fetchDetail(concertId);

  /// 서버 처리 순서(명세 1.3)대로 공연·참여 권한·version·합류 팀 수를 확인하고 바꾼다.
  /// 날짜 규칙(`CONCERT_002`·`CONCERT_011`)은 화면 검증에 맡기고 여기서는 보지 않는다.
  @override
  Future<void> update(int concertId, ConcertUpdate update) async {
    final ConcertDetail loaded;
    try {
      loaded = await fetchDetail(concertId);
    } on ApiException catch (error) {
      throw ConcertEditFailure(
        error.statusCode == 403
            ? ConcertEditFailureReason.forbidden
            : ConcertEditFailureReason.missing,
        cause: error,
      );
    }
    // 조회를 기다리는 사이 다른 저장이 끝날 수 있다. 비교와 기록 사이에는 await가 없다.
    _saved[concertId] = applyUpdate(_saved[concertId] ?? loaded, update);
  }

  /// 현재 상세의 version과 합류 팀 수를 확인하고 저장할 상세를 만든다.
  static ConcertDetail applyUpdate(
    ConcertDetail current,
    ConcertUpdate update,
  ) {
    if (current.status == ConcertStatus.ended) {
      throw const ConcertEditFailure(ConcertEditFailureReason.ended);
    }
    if (update.version != current.version) {
      throw const ConcertEditFailure(ConcertEditFailureReason.conflict);
    }
    if (update.recruitTeamCount < (current.recruitment?.joinedTeamCount ?? 0)) {
      throw const ConcertEditFailure(
        ConcertEditFailureReason.invalid,
        issues: {
          ConcertEditField.recruitTeamCount: ConcertEditIssue.belowJoinedTeams,
        },
      );
    }
    return current.copyWith(
      title: update.title,
      // 서버처럼 중복 장르를 하나로 합친다.
      genres: List.unmodifiable(update.genres.toSet()),
      genreCustomName: update.selectedGenreCustomName,
      recruitTeamCount: update.recruitTeamCount,
      performDate: update.performDate,
      startTime: update.startTime,
      endTime: update.endTime,
      place: update.place,
      address: update.address,
      region: update.region,
      coordinates: update.coordinates,
      rentalFee: update.rentalFee,
      posterImageUrl: update.posterImageUrl,
      // 명세: 공연 정보 수정은 모집 공고에도 반영된다.
      recruitment: current.recruitment?.copyWith(
        recruitTeamCount: update.recruitTeamCount,
      ),
      version: current.version + 1,
    );
  }
}
