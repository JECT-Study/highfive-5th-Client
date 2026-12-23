import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/widgets/band_profile_sections.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_card.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_page_header.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_concert_poster.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/photo_viewer.dart';

const _first = 'https://images.example/1.png';
const _second = 'https://images.example/2.png';

void main() {
  final now = DateTime.utc(2026, 12, 3);
  // 목록 응답에는 대표 사진 주소만 있고 사진 목록은 비어 있다.
  final post = FeedPost(
    feedId: 1,
    concertId: 12,
    author: const FeedAuthor(nickname: '코코'),
    isMine: false,
    isNotice: false,
    visibility: FeedVisibility.all,
    bands: const [],
    title: '제목',
    body: '본문',
    createdAt: now,
    thumbnailUrl: _first,
  );
  final screens = <String, (Widget, List<String>, int)>{
    '피드 목록의 대표 사진': (
      FeedPostCard(post: post, now: now, onTap: () => fail('사진을 눌렀는데 글이 열렸다')),
      [_first],
      0,
    ),
    '공연 페이지 포스터': (
      ConcertPageHeader(
        detail: FakeConcertRepository.sample.copyWith(posterImageUrl: _first),
        onEdit: null,
        clock: () => now,
      ),
      [_first],
      0,
    ),
    '티켓 미리보기 포스터': (const TicketConcertPoster(url: _first), [_first], 0),
    '밴드 사진 목록의 두 번째 사진': (
      const BandMediaSection(
        media: [
          BandPhoto(imageUrl: _first),
          BandVideo(url: 'https://youtu.be/x', thumbnailUrl: null),
          BandPhoto(imageUrl: _second),
        ],
      ),
      [_first, _second],
      1,
    ),
  };

  for (final MapEntry(key: name, value: (screen, urls, index))
      in screens.entries) {
    testWidgets('$name를 누르면 줄이지 않은 원본을 크게 띄운다', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: SingleChildScrollView(child: screen)),
          ),
        ),
      );
      final photo = screen is BandMediaSection
          ? find
                .descendant(
                  of: find.byType(BandMediaSection),
                  matching: find.byType(InkWell),
                )
                .last
          : find.byType(ZoomablePhoto);
      await tester.tap(photo);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final viewer = tester.widget<PhotoViewer>(find.byType(PhotoViewer));
      expect(viewer.photos, [for (final url in urls) NetworkImage(url)]);
      expect(viewer.initialIndex, index);
    });
  }
}
