import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../providers/band_profile_providers.dart';

/// 마이페이지 `내 활동` 탭의 `내 밴드`(Figma 2216:138536). 밴드 사진과 이름을 가로로 늘어놓는다.
/// 누르면 [onOpenBand]로 그 밴드의 프로필을 연다. 라우터가 마이페이지에 넣는다.
///
/// 읽는 중이면 아무것도 그리지 않는다. 속한 밴드가 없으면(예: 대표자가 내보냄)
/// 밴드 만들기·초대코드 입력하기 안내를 보인다 (Figma 2216:136878, 기능명세서 49).
class MyBandsSection extends ConsumerWidget {
  const MyBandsSection({
    super.key,
    required this.onOpenBand,
    required this.onCreateBand,
    required this.onJoinBand,
  });

  final ValueChanged<int> onOpenBand;

  /// 밴드 만들기. 라우터가 새 밴드 화면을 연다.
  final VoidCallback onCreateBand;

  /// 초대코드 입력하기. 라우터가 코드 입력 화면을 연다.
  final VoidCallback onJoinBand;

  static const createButtonKey = ValueKey('my_bands_create');
  static const joinButtonKey = ValueKey('my_bands_join');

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
    final list = bands.value;
    if (list == null) return const SizedBox.shrink();
    if (list.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2,
        children: [
          title,
          _NoBandsMessage(onCreate: onCreateBand, onJoin: onJoinBand),
        ],
      );
    }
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
                                  final url? => Image.network(
                                    url,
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
            ],
          ),
        ),
      ],
    );
  }
}

/// Figma `Frame 2087329175`(2216:136878). 회색 상자 안 안내 두 줄과 버튼 두 개.
class _NoBandsMessage extends StatelessWidget {
  const _NoBandsMessage({required this.onCreate, required this.onJoin});

  final VoidCallback onCreate;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x2_5,
          vertical: AppSpacing.x5,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.x2_5,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.x1,
              children: [
                Text(
                  '아직 속한 밴드가 없어요',
                  style: textStyles.title1Bold.copyWith(
                    color: colors.labelNormal,
                  ),
                ),
                Text(
                  '밴드를 만들거나 방 코드로 합류해 보세요',
                  style: textStyles.body1Regular.copyWith(
                    color: colors.labelNeutral,
                  ),
                ),
              ],
            ),
            Row(
              spacing: AppSpacing.x2,
              children: [
                Expanded(
                  child: AppButton(
                    key: MyBandsSection.createButtonKey,
                    label: '밴드 만들기',
                    size: AppButtonSize.medium,
                    onPressed: onCreate,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    key: MyBandsSection.joinButtonKey,
                    label: '초대코드 입력하기',
                    variant: AppButtonVariant.weak,
                    size: AppButtonSize.medium,
                    onPressed: onJoin,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
