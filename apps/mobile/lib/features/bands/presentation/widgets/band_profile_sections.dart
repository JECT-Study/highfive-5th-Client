import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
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
