import '../core/error/app_exception.dart';
import '../features/performances/data/repositories/concert_edit_repository.dart';
import '../features/performances/data/repositories/concert_participants_repository.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';
import '../features/performances/data/repositories/fake_concert_management_repository.dart';
import '../features/performances/data/repositories/fake_my_concerts_repository.dart';
import '../features/performances/models/concert_edit_failure.dart';
import '../features/performances/models/concert_update.dart';
import '../features/recruitments/data/repositories/dev_mock_recruit_post_repository.dart';
import '../features/recruitments/data/repositories/recruit_post_repository.dart';

/// 명시적 dev 목업의 목록·상세·수정·공고에 같은 세션의 삭제 기록과 공연을 연결한다.
class DevMockConcertSession extends FakeConcertManagementRepository
    implements ConcertEditRepository {
  DevMockConcertSession(
    this._concerts,
    ConcertParticipantsRepository participants,
    RecruitPostRepository remotePosts,
    DevMockRecruitPostIds ids,
  ) : super(_concerts, participants) {
    posts = DevMockRecruitPostRepository(
      remotePosts,
      _concerts,
      ids: ids,
      checkAvailable: checkAvailable,
    );
  }

  final DevMockConcertRepository _concerts;
  late final DevMockRecruitPostRepository posts;
  late final myConcerts = FakeMyConcertsRepository(
    this,
    concertIds: const [DevMockConcertRepository.mockConcertId],
  );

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
