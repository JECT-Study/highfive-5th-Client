import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../providers/band_profile_providers.dart';

/// 마이페이지 `내 활동` 탭의 `내 밴드`(Figma 2216:138536). 밴드 사진과 이름을 가로로 늘어놓는다.
/// 누르면 [onOpenBand]로 그 밴드의 프로필을 연다. 라우터가 마이페이지에 넣는다.
/// 맨 끝의 "+" 원은 [onAddBand]로 밴드 시작(만들기·코드로 합류하기)을 연다 (Figma 3216:60338).
///
/// 읽는 중이면 아무것도 그리지 않는다 (빈 상태 카드는 시안에 없어 "+"만 보인다).
class MyBandsSection extends ConsumerWidget {
  const MyBandsSection({
    super.key,
    required this.onOpenBand,
    required this.onAddBand,
  });

  final ValueChanged<int> onOpenBand;
  final VoidCallback onAddBand;

  static const addButtonKey = ValueKey('my_bands_add');

  static const _itemWidth = 60.0; // Figma: Band Item 폭 = 사진 지름 = 이름표 폭

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bands = ref.watch(myBandsProvider);
    final colors = context.colors;
    final title = Text(
      '내 밴드',
      style: context.textStyles.title1Bold.copyWith(color: colors.labelNormal),
    );
    if (bands.hasError && !bands.isLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.x2,
        children: [
          title,
          TextButton(
            onPressed: () => ref.invalidate(myBandsProvider),
            child: const Text('내 밴드를 불러오지 못했어요. 다시 시도'),
          ),
        ],
      );
    }
    if (!bands.hasValue) return const SizedBox.shrink();
    final list = bands.value!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x3,
      children: [
        title,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.x5,
            children: [
              for (final band in list)
                Semantics(
                  button: true,
                  label: '${band.name} 프로필',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onOpenBand(band.bandId),
                    child: SizedBox(
                      width: _itemWidth,
                      child: Column(
                        spacing: AppSpacing.x3,
                        children: [
                          ClipOval(
                            child: SizedBox.square(
                              dimension: _itemWidth,
                              child: ColoredBox(
                                color: colors.fillStrong,
                                child: switch (band.profileImageUrl) {
                                  final url? => Image(
                                    image: thumbnailImage(
                                      context,
                                      NetworkImage(url),
                                      _itemWidth,
                                    ),
                                    fit: BoxFit.cover,
                                    errorBuilder: (
                                      context,
                                      error,
                                      stackTrace,
                                    ) => const SizedBox.expand(),
                                  ),
                                  null => null,
                                },
                              ),
                            ),
                          ),
                          AppTag(label: band.name, size: AppTagSize.medium),
                        ],
                      ),
                    ),
                  ),
                ),
              Semantics(
                button: true,
                label: '밴드 만들기 또는 합류하기',
                excludeSemantics: true,
                child: GestureDetector(
                  key: addButtonKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: onAddBand,
                  child: ClipOval(
                    child: SizedBox.square(
                      dimension: _itemWidth,
                      child: ColoredBox(
                        color: colors.fillStrong,
                        child: Center(
                          child: AppIcon(
                            AppIcons.add,
                            color: colors.iconNormal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
