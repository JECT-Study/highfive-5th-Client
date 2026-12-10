import '../core/error/app_exception.dart';
import '../features/lineup/data/services/lineup_service.dart';
import '../features/performances/data/repositories/concert_edit_repository.dart';
import '../features/performances/data/repositories/concert_participants_repository.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';
import '../features/performances/data/repositories/fake_my_concerts_repository.dart';
import '../features/performances/data/services/concert_management_service.dart';
import '../features/performances/models/concert_edit_failure.dart';
import '../features/performances/models/concert_participant.dart';
import '../features/performances/models/concert_update.dart';
import '../features/recruitments/data/repositories/dev_mock_recruit_post_repository.dart';
import '../features/recruitments/data/repositories/recruit_post_repository.dart';
import 'concert_lineup_session.dart';
import 'dev_mock_lineup_repository.dart';

/// 명시적 dev 목업의 목록·상세·수정·공고에 같은 세션의 삭제 기록과 공연을 연결한다.
class DevMockConcertSession extends ConcertLineupSession
    implements ConcertEditRepository {
  DevMockConcertSession(
    this._concerts,
    ConcertParticipantsRepository participants,
    RecruitPostRepository remotePosts,
    DevMockRecruitPostIds ids, {
    required LineupService lineupService,
    required ConcertManagementService managementService,
  }) : super(
         _concerts,
         participants,
         lineupService,
         managementService,
         localConcertId: DevMockConcertRepository.mockConcertId,
       ) {
    posts = DevMockRecruitPostRepository(
      remotePosts,
      _concerts,
      ids: ids,
      checkAvailable: checkAvailable,
    );
  }

  final DevMockConcertRepository _concerts;
  @override
  late final DevMockLineupRepository lineup = DevMockLineupRepository(
    super.lineup,
    checkAvailable,
  );
  late final DevMockRecruitPostRepository posts;
  late final myConcerts = FakeMyConcertsRepository(
    this,
    concertIds: const [DevMockConcertRepository.mockConcertId],
  );

  @override
  Future<ConcertRoster> readRoster(int concertId) async {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return super.readRoster(concertId);
    }
    final preview = await lineup.getLineup(concertId);
    return ConcertRoster([
      for (final team in preview.teams)
        ConcertParticipant(
          bandId: team.band.bandId,
          name: team.band.name,
          isHost: team.isHost,
          genres: team.band.genres,
          genreCustomName: team.band.genreCustomName,
          profileImageUrl: team.band.profileImageUrl,
          memberCount: team.band.memberCount,
          setlistPreview: team.setlistPreview,
          setlistTotalCount: team.setlistTotalCount,
        ),
    ], emptySlotCount: preview.emptySlotCount);
  }

  @override
  Future<void> removeBand(int concertId, int bandId) async {
    await super.removeBand(concertId, bandId);
    if (concertId == DevMockConcertRepository.mockConcertId) {
      lineup.forgetBand(concertId, bandId);
    }
  }

  @override
  Future<void> deleteConcert(int concertId) async {
    await super.deleteConcert(concertId);
    if (concertId == DevMockConcertRepository.mockConcertId) {
      lineup.forgetConcert(concertId);
    }
  }

  @override
  void endSession() {
    super.endSession();
    lineup.forgetConcert(DevMockConcertRepository.mockConcertId);
  }

  @override
  Future<void> update(int concertId, ConcertUpdate update) async {
    try {
      checkAvailable(concertId);
    } on ApiException catch (error) {
      throw ConcertEditFailure(
        error.statusCode == 404
            ? ConcertEditFailureReason.missing
            : ConcertEditFailureReason.forbidden,
        cause: error,
      );
    }
    await _concerts.update(concertId, update);
  }
}
