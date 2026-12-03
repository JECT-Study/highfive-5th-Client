import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';

const _valid = FeedPostDraft(title: '리허설 공지', body: '토요일 3시에 모여요');

void main() {
  test('제목과 본문이 있으면 보낼 수 있다', () {
    expect(_valid.validate(), isEmpty);
  });

  test('제목은 없어도 되고, 본문이 비면 알린다', () {
    expect(const FeedPostDraft(body: '본문만').validate(), isEmpty);
    expect(const FeedPostDraft().validate(), {
      FeedPostField.body: FeedPostIssue.missing,
    });
  });

  test('공백만 있는 본문은 빈 값으로 본다', () {
    expect(_valid.copyWith(body: ' \n ').validate().keys, [FeedPostField.body]);
  });

  test('우리 팀만인데 고른 팀이 없으면 알린다', () {
    expect(_valid.copyWith(visibility: FeedVisibility.team).validate(), {
      FeedPostField.bands: FeedPostIssue.missing,
    });
    expect(
      _valid.copyWith(visibility: FeedVisibility.team, bandIds: {1}).validate(),
      isEmpty,
    );
  });

  test('서버 최대를 넘으면 알린다', () {
    final draft = _valid.copyWith(
      title: 'a' * (FeedPostDraft.titleMaxLength + 1),
      body: 'b' * (FeedPostDraft.bodyMaxLength + 1),
      photoPaths: List.filled(FeedPostDraft.photoMaxCount + 1, 'p.jpg'),
      linkUrls: List.filled(FeedPostDraft.linkMaxCount + 1, 'https://a.b'),
    );
    expect(draft.validate(), {
      FeedPostField.title: FeedPostIssue.tooLong,
      FeedPostField.body: FeedPostIssue.tooLong,
      FeedPostField.photos: FeedPostIssue.tooLong,
      FeedPostField.links: FeedPostIssue.tooLong,
    });
  });

  test('공지사항 줄은 제목이, 없으면 본문 첫 줄이 보인다', () {
    FeedPost post(String title) => FeedPost(
      feedId: 1,
      concertId: 5,
      author: const FeedAuthor(nickname: '코코'),
      isMine: false,
      isNotice: true,
      visibility: FeedVisibility.all,
      bands: const [],
      title: title,
      body: ' 리허설 3시\n합주실 ',
      createdAt: DateTime(2026, 12, 3),
    );
    expect(post('리허설 공지').headline, '리허설 공지');
    expect(post('  ').headline, '리허설 3시');
  });

  test('글을 수정 폼 값으로 옮기면 공개 대상 밴드 ID가 남는다', () {
    final post = FeedPost(
      feedId: 3,
      concertId: 5,
      author: const FeedAuthor(nickname: '코코'),
      isMine: true,
      isNotice: true,
      visibility: FeedVisibility.team,
      bands: const [FeedBand(bandId: 7, name: '오프비트')],
      title: '제목',
      body: '본문',
      createdAt: DateTime(2026, 12, 3),
      linkUrls: const ['https://a.b'],
    );
    final draft = post.toDraft();
    expect(draft.isNotice, isTrue);
    expect(draft.visibility, FeedVisibility.team);
    expect(draft.bandIds, {7});
    expect(draft.linkUrls, ['https://a.b']);
  });

  test('우리 팀 칩은 팀 공개 글만 보인다', () {
    FeedPost post(FeedVisibility visibility) => FeedPost(
      feedId: 1,
      concertId: 5,
      author: const FeedAuthor(nickname: '코코'),
      isMine: false,
      isNotice: false,
      visibility: visibility,
      bands: const [],
      title: '제목',
      body: '본문',
      createdAt: DateTime(2026, 12, 3),
    );
    expect(post(FeedVisibility.all).matches(FeedScope.team), isFalse);
    expect(post(FeedVisibility.team).matches(FeedScope.team), isTrue);
    expect(post(FeedVisibility.all).matches(FeedScope.all), isTrue);
  });
}
