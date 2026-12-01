import '../../../performances/data/repositories/dev_mock_concert_repository.dart';
import '../../../performances/models/concert_detail.dart';
import '../../../performances/models/concert_genre_label.dart';
import '../../../performances/models/recruitment_status.dart';
import '../../models/recruit_post_detail.dart';
import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_editable.dart';
import '../../models/recruit_post_failure.dart';
import 'recruit_post_repository.dart';

/// dev flavor + `--dart-define=MOCK_CONCERT=true` 전용: 목업 공연([DevMockConcertRepository])의 공고를 메모리로 쓴다. 다른 공연·공고는 [_remote]로 보낸다.
/// 서버 규칙(공연당 공고 하나, 마감 공고는 수정·마감 불가, 삭제 후 다시 작성)을 흉내 낸다.
/// 기본 dev·prod에는 등록하지 않는다 (`app/di.dart`).
class DevMockRecruitPostRepository implements RecruitPostRepository {
  DevMockRecruitPostRepository(this._remote, this._concerts);

  final RecruitPostRepository _remote;
  final DevMockConcertRepository _concerts;

  /// 목업 공고 ID. 다시 쓰면 서버처럼 새 ID를 준다.
  int _nextPostId = 990100;
  int? _postId;
  RecruitPostDraft? _draft;
  bool _closed = false;
  bool _favorite = false;

  static const _delay = Duration(milliseconds: 400);

  bool _isMockPost(int recruitPostId) => recruitPostId == _postId;

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) async {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return _remote.create(concertId, draft);
    }
    await Future<void>.delayed(_delay);
    if (_postId != null) {
      throw const RecruitPostFailure(RecruitPostFailureReason.alreadyExists);
    }
    _postId = ++_nextPostId;
    _draft = draft;
    _closed = false;
    _publish();
    return _postId!;
  }

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) async {
    if (!_isMockPost(recruitPostId)) {
      return _remote.fetchEditable(recruitPostId);
    }
    await Future<void>.delayed(_delay);
    return RecruitPostEditable(
      recruitPostId: recruitPostId,
      closed: _closed,
      draft: _draft!,
      performDate: DateTime.tryParse(_concerts.mock.performDate ?? ''),
    );
  }

  /// 목업 공연은 내가 주최 대표자라 공고 관리 화면(`mine`)으로 보인다.
  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) async {
    if (!_isMockPost(recruitPostId)) return _remote.fetchDetail(recruitPostId);
    await Future<void>.delayed(_delay);
    final draft = _draft!;
    final concert = _concerts.mock;
    String two(int value) => value.toString().padLeft(2, '0');
    final deadline = draft.deadline!;
    return RecruitPostDetail(
      recruitPostId: recruitPostId,
      closed: _closed,
      deadline: '${deadline.year}-${two(deadline.month)}-${two(deadline.day)}',
      careerLevel: draft.careerLevel,
      teamTypes: draft.teamTypes.toList(),
      description: draft.description,
      joinedTeamCount: 0,
      recruitTeamCount: concert.recruitTeamCount,
      concert: RecruitPostConcert(
        concertId: concert.concertId,
        title: concert.title,
        genres: concert.genres.map(concertGenreLabel).nonNulls.toList(),
        performDate: concert.performDate,
        startTime: concert.startTime,
        endTime: concert.endTime,
        place: concert.place,
        address: concert.address,
        region: concert.region,
        rentalFee: concert.rentalFee,
        posterImageUrl: concert.posterImageUrl,
      ),
      teams: [
        RecruitPostTeam(
          bandId: concert.hostBandId,
          name: '[목업] 주최 밴드',
          host: true,
        ),
      ],
      favorite: _favorite,
      mine: true,
      canInquire: false,
    );
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async {
    if (!_isMockPost(recruitPostId)) {
      return _remote.setFavorite(recruitPostId, favorite: favorite);
    }
    await Future<void>.delayed(_delay);
    _favorite = favorite;
  }

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) async {
    if (!_isMockPost(recruitPostId)) {
      return _remote.update(recruitPostId, draft);
    }
    await Future<void>.delayed(_delay);
    if (_closed) {
      throw const RecruitPostFailure(RecruitPostFailureReason.postClosed);
    }
    _draft = draft;
    _publish();
  }

  @override
  Future<void> close(int recruitPostId) async {
    if (!_isMockPost(recruitPostId)) return _remote.close(recruitPostId);
    await Future<void>.delayed(_delay);
    if (_closed) {
      throw const RecruitPostFailure(RecruitPostFailureReason.postClosed);
    }
    _closed = true;
    _publish();
  }

  @override
  Future<void> delete(int recruitPostId) async {
    if (!_isMockPost(recruitPostId)) return _remote.delete(recruitPostId);
    await Future<void>.delayed(_delay);
    _postId = null;
    _draft = null;
    _closed = false;
    _concerts.setRecruitment(null);
  }

  /// 공고 값을 목업 공연의 모집 현황으로 옮긴다.
  void _publish() {
    final deadline = _draft!.deadline!;
    String two(int value) => value.toString().padLeft(2, '0');
    _concerts.setRecruitment(
      ConcertRecruitment(
        recruitPostId: _postId!,
        status: _closed
            ? RecruitmentStatus.closed
            : RecruitmentStatus.recruiting,
        deadline:
            '${deadline.year}-${two(deadline.month)}-${two(deadline.day)}',
        joinedTeamCount: 0,
        recruitTeamCount: _concerts.mock.recruitTeamCount,
        newInquiryCount: 0,
      ),
    );
  }
}
