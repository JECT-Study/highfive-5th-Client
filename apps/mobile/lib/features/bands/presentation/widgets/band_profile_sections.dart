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

/// 내 밴드 `영상`·`사진` 머리줄: 왼쪽 제목, 오른쪽 작은 보조 글자(개수·전체 보기).
class _MediaHeader extends StatelessWidget {
  const _MediaHeader({required this.title, required this.trailing, this.onTap});

  final String title;
  final String trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final trailingText = Text(
      trailing,
      style: context.textStyles.caption1Regular.copyWith(
        color: colors.labelSupporting,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: context.textStyles.title1Bold.copyWith(
            color: colors.labelNormal,
          ),
        ),
        if (onTap case final onTap?)
          InkWell(onTap: onTap, child: trailingText)
        else
          trailingText,
      ],
    );
  }
}

/// 영상 링크 주소의 서비스 이름 (예: 유튜브). 모르는 주소면 도메인을 보인다.
String bandVideoPlatform(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return switch (host) {
    _ when host.contains('youtu') => '유튜브',
    _ when host.contains('instagram') => '인스타그램',
    _ when host.contains('tiktok') => '틱톡',
    _ when host.contains('soundcloud') => '사운드클라우드',
    _ when host.contains('vimeo') => '비메오',
    _ => host.startsWith('www.') ? host.substring(4) : host,
  };
}

/// 영상 링크를 줄에 보일 때 앞의 `https://`·`www.`를 뺀다.
String bandVideoDisplayUrl(String url) =>
    url.replaceFirst(RegExp(r'^https?://'), '').replaceFirst('www.', '');

/// 내 밴드 `영상`(Figma 3104:48882). 오른쪽 위에 개수, 한 줄에 영상 하나(재생 표시·주소·서비스 이름·>).
/// 누르면 링크를 앱 밖에서 연다.
class BandVideosSection extends ConsumerWidget {
  const BandVideosSection({super.key, required this.videos});

  final List<BandVideo> videos;

  static const _thumbSize = 44.0; // Figma: PhotoList 44
  static const _playSize = 12.0; // Figma: play 10.56
  static const _chevronSize = 16.0; // Figma: arrow16

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        _MediaHeader(title: '영상', trailing: '${videos.length}개'),
        for (final video in videos)
          Material(
            color: colors.fillStrong,
            borderRadius: BorderRadius.circular(AppRadius.md),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openBandLink(context, ref, video.url),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.x3),
                child: Row(
                  spacing: AppSpacing.x3,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      child: SizedBox.square(
                        dimension: _thumbSize,
                        child: ColoredBox(
                          // Figma #3D3D42는 팔레트에 없어 가장 가까운 한 단 밝은 채움을 쓴다.
                          color: colors.fillEmphasis,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (video.thumbnailUrl case final thumb?)
                                Image(
                                  image: thumbnailImage(
                                    context,
                                    NetworkImage(thumb),
                                    _thumbSize,
                                  ),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox.shrink(),
                                ),
                              Center(
                                child: AppIcon(
                                  AppIcons.play,
                                  size: _playSize,
                                  color: colors.labelNormal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.x0_5,
                        children: [
                          Text(
                            bandVideoDisplayUrl(video.url),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textStyles.body1Bold.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                          Text(
                            bandVideoPlatform(video.url),
                            style: textStyles.caption1Regular.copyWith(
                              color: colors.labelSupporting,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Transform.flip(
                      flipX: true,
                      child: AppIcon(
                        AppIcons.chevronLeft,
                        size: _chevronSize,
                        color: colors.labelSupporting,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 내 밴드 `사진`(Figma 3104:48904). 정사각 4칸을 한 줄에 두고, 넘치면 마지막 칸에 `+N`.
/// 칸이나 "전체 보기"를 누르면 사진을 크게 띄운다.
class BandPhotosSection extends StatelessWidget {
  const BandPhotosSection({super.key, required this.photos});

  final List<BandPhoto> photos;

  static const _columns = 4; // Figma: PhotoGrid 한 줄 4칸

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    void open(int index) => showPhotoViewer(
      context,
      photos: [for (final photo in photos) NetworkImage(photo.imageUrl)],
      index: index,
    );
    final shown = photos.length > _columns ? _columns : photos.length;
    final hidden = photos.length - _columns + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        _MediaHeader(
          title: '사진',
          trailing: '전체 보기 (${photos.length})',
          onTap: () => open(0),
        ),
        Row(
          spacing: AppSpacing.x2,
          children: [
            for (var i = 0; i < _columns; i++)
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: i >= shown
                      ? const SizedBox.shrink()
                      : Material(
                          color: colors.fillStrong,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => open(i),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) => Image(
                                    image: thumbnailImage(
                                      context,
                                      NetworkImage(photos[i].imageUrl),
                                      constraints.maxWidth,
                                    ),
                                    fit: BoxFit.cover,
                                    errorBuilder: (
                                      context,
                                      error,
                                      stackTrace,
                                    ) => const SizedBox.shrink(),
                                  ),
                                ),
                                if (i == _columns - 1 && hidden > 1)
                                  ColoredBox(
                                    color: colors.materialDimmer,
                                    child: Center(
                                      child: Text(
                                        '+$hidden',
                                        style: context.textStyles.title1Bold
                                            .copyWith(
                                              color: colors.labelNormal,
                                            ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
          ],
        ),
      ],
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
