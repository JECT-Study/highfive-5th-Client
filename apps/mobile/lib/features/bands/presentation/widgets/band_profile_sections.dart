import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/photo_viewer.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/band_profile.dart';
import '../providers/band_profile_providers.dart';

/// 프로필 섹션 하나: 굵은 제목 아래에 내용. Figma 섹션 제목은 Title/1(B), 제목과 내용 사이 8이다.
class BandProfileSection extends StatelessWidget {
  const BandProfileSection({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Text(
          title,
          style: context.textStyles.title1Bold.copyWith(
            color: context.colors.labelNormal,
          ),
        ),
        child,
      ],
    );
  }
}

/// Figma `밴드 소개`(2216:137756). 회색 상자 안에 소개 글 전체를 보인다.
class BandIntroSection extends StatelessWidget {
  const BandIntroSection({super.key, required this.intro});

  final String intro;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return BandProfileSection(
      title: '밴드 소개',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.backgroundAlternative,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x3_5),
          child: Text(
            intro,
            style: context.textStyles.body1Regular.copyWith(
              color: colors.labelNormal,
            ),
          ),
        ),
      ),
    );
  }
}

/// 외부 링크를 연다. 열지 못하면(앱·브라우저 없음, 웹 주소가 아님) 스낵바로 알린다.
Future<void> openBandLink(
  BuildContext context,
  WidgetRef ref,
  String url,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final opened = await ref.read(bandProfileLinkOpenerProvider).openWeb(url);
  if (!opened) {
    messenger.showSnackBar(const SnackBar(content: Text('링크를 열 수 없어요.')));
  }
}

/// Figma `SNS`(2216:137802). 링크마다 둥근 칩 하나를 세로로 쌓고, 누르면 앱 밖에서 연다.
class BandSnsSection extends ConsumerWidget {
  const BandSnsSection({super.key, required this.links});

  final List<BandSnsLink> links;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    return BandProfileSection(
      title: 'SNS',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.x2,
        children: [
          for (final link in links)
            Material(
              color: colors.backgroundAlternative,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openBandLink(context, ref, link.url),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.x3,
                    vertical: AppSpacing.x2,
                  ),
                  child: Text(
                    link.label,
                    style: context.textStyles.body1Regular.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Figma `사진, 영상 N`(2217:124077). 100 × 100 칸을 가로로 넘겨 본다.
/// 사진은 누르면 크게 띄우고, 가운데 재생 표시가 있는 영상은 링크를 앱 밖에서 연다.
class BandMediaSection extends ConsumerWidget {
  const BandMediaSection({super.key, required this.media});

  final List<BandMedia> media;

  static const _tileSize = 100.0; // Figma: PhotoList 한 칸

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final photos = media.whereType<BandPhoto>().toList();
    return BandProfileSection(
      title: '사진, 영상 ${media.length}',
      child: SizedBox(
        height: _tileSize,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: media.length,
          separatorBuilder: (context, index) =>
              const SizedBox(width: AppSpacing.x2_5),
          itemBuilder: (context, index) {
            final (imageUrl, videoUrl) = switch (media[index]) {
              BandPhoto(:final imageUrl) => (imageUrl, null),
              BandVideo(:final url, :final thumbnailUrl) => (thumbnailUrl, url),
            };
            return Material(
              color: colors.fillStrong,
              borderRadius: BorderRadius.circular(AppRadius.md),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: switch (media[index]) {
                  final BandPhoto photo => () => showPhotoViewer(
                    context,
                    photos: [
                      for (final photo in photos) NetworkImage(photo.imageUrl),
                    ],
                    index: photos.indexOf(photo),
                  ),
                  BandVideo(:final url) => () => openBandLink(
                    context,
                    ref,
                    url,
                  ),
                },
                child: SizedBox.square(
                  dimension: _tileSize,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (imageUrl != null)
                        Image(
                          image: thumbnailImage(
                            context,
                            NetworkImage(imageUrl),
                            _tileSize,
                          ),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.shrink(),
                        ),
                      if (videoUrl != null)
                        Center(
                          child: Semantics(
                            label: '영상 열기',
                            child: AppIcon(
                              AppIcons.play,
                              color: imageUrl == null
                                  ? colors.labelNeutral
                                  : colors.staticWhite,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
