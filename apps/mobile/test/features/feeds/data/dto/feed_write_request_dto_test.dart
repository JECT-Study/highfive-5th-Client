import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/data/dto/feed_write_request_dto.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';

void main() {
  test('빈 링크 줄은 빼고 앞뒤 공백을 지워 보낸다', () {
    const draft = FeedPostDraft(
      title: '리허설',
      body: '순서',
      linkUrls: [' https://a.b ', '', '   ', 'https://c.d'],
    );

    final request = FeedWriteRequestDto.fromDraft(draft);

    expect(request.linkUrls, ['https://a.b', 'https://c.d']);
  });

  test('빈 줄은 링크 개수 검사에 세지 않는다', () {
    const draft = FeedPostDraft(
      title: '리허설',
      body: '순서',
      linkUrls: ['https://a.b', 'https://c.d', 'https://e.f', ''],
    );

    expect(draft.validate(), isNot(contains(FeedPostField.links)));
  });
}
