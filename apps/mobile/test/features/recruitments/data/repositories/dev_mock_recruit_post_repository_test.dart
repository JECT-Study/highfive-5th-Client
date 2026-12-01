import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/recruitment_status.dart';
import 'package:highfive/features/recruitments/data/repositories/dev_mock_recruit_post_repository.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';

/// 목업 공연이 아닌 요청이 서버로 가는지 기록한다.
class _Remote implements RecruitPostRepository {
  final calls = <String>[];

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) async {
    calls.add('create $concertId');
    return 1;
  }

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) async =>
      calls.add('update $recruitPostId');

  @override
  Future<void> close(int recruitPostId) async =>
      calls.add('close $recruitPostId');

  @override
  Future<void> delete(int recruitPostId) async =>
      calls.add('delete $recruitPostId');
}

final _draft = RecruitPostDraft(
  careerLevel: RecruitCareerLevel.any,
  teamTypes: const {RecruitTeamType.anyone},
  deadline: DateTime(2027, 3, 1),
  description: '목업',
);

void main() {
  const mockId = DevMockConcertRepository.mockConcertId;
  late _Remote remote;
  late DevMockConcertRepository concerts;
  late DevMockRecruitPostRepository posts;

  setUp(() {
    remote = _Remote();
    concerts = DevMockConcertRepository(FakeConcertRepository());
    posts = DevMockRecruitPostRepository(remote, concerts);
  });

  test('목업 공연은 대표자이고 공고 없이 시작하며, 다른 ID는 원래 저장소로 읽는다', () async {
    final mock = await concerts.fetchDetail(mockId);
    expect(mock.myPermissions.isHostLeader, isTrue);
    expect(mock.recruitment, isNull);
    expect((await concerts.fetchDetail(12)).concertId, 12);
  });

  test('작성·마감·삭제가 목업 공연의 모집 현황에 반영된다', () async {
    final id = await posts.create(mockId, _draft);
    expect(
      (await concerts.fetchDetail(mockId)).recruitment?.status,
      RecruitmentStatus.recruiting,
    );
    await expectLater(
      posts.create(mockId, _draft),
      throwsA(isA<RecruitPostFailure>()),
    );

    await posts.close(id);
    expect(
      (await concerts.fetchDetail(mockId)).recruitment?.status,
      RecruitmentStatus.closed,
    );
    expect((await posts.fetchEditable(id)).closed, isTrue);

    await posts.delete(id);
    expect((await concerts.fetchDetail(mockId)).recruitment, isNull);
    expect(await posts.create(mockId, _draft), isNot(id));
    expect(remote.calls, isEmpty);
  });

  test('목업이 아닌 공연·공고는 서버 저장소로 보낸다', () async {
    await posts.create(12, _draft);
    await posts.close(5);
    expect(remote.calls, ['create 12', 'close 5']);
  });
}
