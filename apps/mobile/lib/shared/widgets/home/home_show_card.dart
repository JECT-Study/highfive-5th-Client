import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_component_tokens.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_button.dart';
import '../app_icon.dart';
import '../app_tag.dart';
import '../show/show_meta_text.dart';

/// 숫자 칸 하나 (예: 신청 30, 입장 예정 70명).
typedef HomeShowStat = ({String label, String value});

/// 함께 공연하는 밴드 하나. image가 없으면 회색 자리를 그린다.
typedef HomeShowBand = ({String name, ImageProvider? image});

/// Figma `CardLarge`의 `Property 1`: default → summary, ticket → ticket, d-day → dDay.
/// add는 생김새가 전혀 달라 [HomeShowAddCard]로 나눴다.
enum HomeShowCardType { summary, ticket, dDay }

/// Figma `CardLarge` (홈). 홈에서 내가 연 공연 하나의 진행 상황을 보여 주는 큰 카드.
///
/// 가운데는 변형마다 다르다: summary = 숫자 칸, ticket = 함께 공연하는 밴드, dDay = 입장 현황.
/// 공연 당일에는 관객에게 보여 줄 신청 QR과 스태프가 사용할 현장 입장을 따로 표시한다.
class HomeShowCard extends StatelessWidget {
  const HomeShowCard({
    super.key,
    required this.statusLabel,
    required this.title,
    this.type = HomeShowCardType.summary,
    this.roleLabel,
    this.details = const [],
    this.poster,
    this.stats = const [],
    this.nextSchedule,
    this.bandsTitle,
    this.bands = const [],
    this.openSlotLabel,
    this.secondaryLabel,
    this.onSecondaryPressed,
    this.applicationNotice,
    this.primaryLabel,
    this.onPrimaryPressed,
    this.onTap,
  });

  static const summaryHeight = 215.0; // Figma 2217:123566 기본형
  // Figma CardLarge 폭 335, 내용 폭 305. 카드 바깥 여백에서 카드 간격 절반을 뺀 값이다.
  static const horizontalInset = AppSpacing.x5 - AppSpacing.x2_5 / 2;

  /// 진한 태그 (예: 티켓 판매 중, 공연 당일).
  final String statusLabel;
  final String title;
  final HomeShowCardType type;

  /// 진한 태그 옆 회색 태그 (예: 주최).
  final String? roleLabel;

  /// 제목 아래 정보. 가운뎃점으로 이어 한 줄로 보인다 (예: 날짜, 지역, 팀 수).
  final List<String> details;

  /// summary·ticket의 포스터. 없으면 회색 자리를 그린다.
  final ImageProvider? poster;

  /// summary·dDay의 숫자 칸.
  final List<HomeShowStat> stats;

  /// 일정은 숫자 칸과 분리해 좁은 폭에서도 전체 값을 줄바꿈한다.
  final HomeShowStat? nextSchedule;

  /// ticket의 밴드 목록 제목 (예: 함께 공연하는 밴드).
  final String? bandsTitle;
  final List<HomeShowBand> bands;

  /// ticket에서 모집 중인 자리를 더하고 이 글자를 단다 (예: 모집 중).
  final String? openSlotLabel;

  final String? secondaryLabel;
  final VoidCallback? onSecondaryPressed;
  final String? applicationNotice;
  final String? primaryLabel;
  final VoidCallback? onPrimaryPressed;

  /// 카드를 눌렀을 때 (예: 공연 페이지 열기). null이면 카드 자체는 누를 수 없다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final day = type == HomeShowCardType.dDay;
    final hasPoster = !day;
    final Widget? body = switch (type) {
      HomeShowCardType.summary when stats.isNotEmpty => _StatBoxes(
        stats: stats,
      ),
      HomeShowCardType.ticket
          when bandsTitle != null ||
              bands.isNotEmpty ||
              openSlotLabel != null =>
        _Bands(title: bandsTitle, bands: bands, openSlotLabel: openSlotLabel),
      HomeShowCardType.dDay when stats.isNotEmpty => _StatPanel(stats: stats),
      _ => null,
    };

    return Semantics(
      button: onTap != null,
      child: Material(
        color: colors.backgroundAlternative,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        clipBehavior: Clip.antiAlias,
        // 기본 Material 행간 1.4가 자동 행간인 태그·제목까지 늘리지 않게 한다.
        child: DefaultTextStyle.merge(
          style: const TextStyle(height: kTextHeightNone),
          child: InkWell(
            onTap: onTap,
            child: Container(
              // 집계를 기다리는 동안에도 옆으로 넘기던 기본 카드의 높이를 유지한다.
              constraints: body == null && primaryLabel == null
                  ? const BoxConstraints(minHeight: summaryHeight)
                  : null,
              padding: const EdgeInsets.symmetric(
                horizontal: horizontalInset,
                vertical: AppSpacing.x4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x4,
                children: [
                  Row(
                    spacing: AppSpacing.x3_5,
                    children: [
                      if (hasPoster) _Poster(image: poster),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          // 당일 카드의 배지와 제목 간격은 Figma 2217:123833의 11이다.
                          spacing: hasPoster
                              ? AppSpacing.x4
                              : AppTagTokens.squarePaddingY + AppSpacing.x1_5,
                          children: [
                            Wrap(
                              spacing: AppSpacing.x1_5,
                              runSpacing: AppSpacing.x1,
                              children: [
                                AppTag(
                                  label: statusLabel,
                                  backgroundColor: colors.entryAvailableSurface,
                                  foregroundColor: colors.entryAvailableLabel,
                                  size: AppTagSize.medium,
                                ),
                                if (roleLabel case final role?)
                                  AppTag(label: role, size: AppTagSize.medium),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: hasPoster
                                  ? AppSpacing.x2
                                  : AppSpacing.x1,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textStyles.title1Bold.copyWith(
                                    fontWeight: day
                                        ? FontWeight.w600
                                        : FontWeight.w700,
                                    color: colors.labelNormal,
                                  ),
                                ),
                                if (details.isNotEmpty)
                                  if (day)
                                    Text(
                                      details.join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textStyles.caption1Regular
                                          .copyWith(
                                            height: kTextHeightNone,
                                            color: colors.labelNeutral,
                                          ),
                                    )
                                  else
                                    ShowMetaText(details),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ?body,
                  if (nextSchedule case final schedule?)
                    Wrap(
                      key: const ValueKey('home_next_schedule'),
                      spacing: AppSpacing.x2,
                      runSpacing: AppSpacing.x1,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          schedule.label,
                          style: textStyles.caption1Medium.copyWith(
                            color: colors.labelAlternative,
                          ),
                        ),
                        Text(
                          schedule.value,
                          key: const ValueKey('home_next_schedule_value'),
                          softWrap: true,
                          style: textStyles.body1Medium.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                      ],
                    ),
                  if (secondaryLabel != null ||
                      primaryLabel != null ||
                      applicationNotice != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x1_5,
                      children: [
                        if (applicationNotice case final message?)
                          Container(
                            alignment: Alignment.center,
                            constraints: const BoxConstraints(
                              minHeight: _dayActionHeight,
                            ),
                            decoration: BoxDecoration(
                              color: colors.fillStrong,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Text(
                              message,
                              textAlign: TextAlign.center,
                              style: textStyles.body1SemiBold.copyWith(
                                color: colors.labelNeutral,
                              ),
                            ),
                          )
                        else if (secondaryLabel case final label?)
                          _CardAction(
                            label: label,
                            onPressed: onSecondaryPressed,
                            icon: day ? const AppIcon(AppIcons.qr) : null,
                            variant: day
                                ? AppButtonVariant.fill
                                : AppButtonVariant.weak,
                          ),
                        if (primaryLabel case final label?)
                          _CardAction(
                            label: label,
                            onPressed: onPrimaryPressed,
                            icon: day
                                ? const Center(
                                    child: AppIcon(
                                      AppIcons.enter,
                                      size: AppSpacing.x4_5,
                                    ),
                                  )
                                : null,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// 공연 당일의 아이콘 버튼 두 개와 마감 안내는 시안에서 모두 높이 46이다.
const _dayActionHeight = AppButtonTokens.mediumHeight + AppSpacing.x1;

class _CardAction extends StatelessWidget {
  const _CardAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.fill,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final AppButtonVariant variant;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: icon == null ? null : _dayActionHeight,
    child: AppButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      variant: variant,
      iconGap: AppSpacing.x2,
      horizontalPadding: AppSpacing.x3,
    ),
  );
}

/// Figma `CardLarge` (홈). 마지막 공연 다음에 보이는 공연 추가 카드.
class HomeShowAddCard extends StatelessWidget {
  const HomeShowAddCard({super.key, required this.label, required this.onTap});

  /// 줄을 나누려면 `\n`을 넣는다 (예: 공연 열고\n팀 모집하기).
  final String label;
  final VoidCallback? onTap;

  static const minHeight = 217.0; // Figma 2217:123567 추가 카드
  static const _paddingY = AppSpacing.x4_5; // Figma: 위아래 여백

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: colors.labelNormal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.x3_5,
                vertical: _paddingY,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppSpacing.x2,
                children: [
                  AppIcon(AppIcons.add, color: colors.onEmphasis),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: context.textStyles.title2SemiBold.copyWith(
                      height: kTextHeightNone,
                      color: colors.onEmphasis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// 큰 원본은 그리는 크기에 맞춰 디코딩한다. 세로 포스터가 잘리는 경우를 고려해 긴 변의 두 배까지 허용한다.
ImageProvider _thumbnail(
  BuildContext context,
  ImageProvider source,
  double extent,
) {
  if (source is! NetworkImage) return source;
  final pixels = (extent * 2 * MediaQuery.devicePixelRatioOf(context)).ceil();
  return ResizeImage(
    source,
    width: pixels,
    height: pixels,
    policy: ResizeImagePolicy.fit,
  );
}

/// 포스터 자리 (Figma `Image`). 이미지가 없으면 회색 둥근 네모.
class _Poster extends StatelessWidget {
  const _Poster({required this.image});

  final ImageProvider? image;

  static const _width = 80.0; // Figma: 포스터 폭
  static const _height = 100.0; // Figma: 포스터 높이

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('homeShowCard_poster'),
      width: _width,
      height: _height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.fillStrong,
        borderRadius: BorderRadius.circular(AppRadius.md),
        image: switch (image) {
          final image? => DecorationImage(
            image: _thumbnail(context, image, _height),
            fit: BoxFit.cover,
            onError: (_, _) {}, // 원본이 사라져도 카드의 배경과 크기를 유지한다.
          ),
          null => null,
        },
      ),
      child: image == null
          ? ExcludeSemantics(
              child: Text(
                '포스터\n이미지',
                textAlign: TextAlign.center,
                style: context.textStyles.tag2.copyWith(
                  color: context.colors.labelNeutral,
                  fontWeight: FontWeight.w400,
                ),
              ),
            )
          : null,
    );
  }
}

/// summary 숫자 칸: 칸마다 회색 상자 (Figma `Wrap` 안 `Container` 3개).
class _StatBoxes extends StatelessWidget {
  const _StatBoxes({required this.stats});

  final List<HomeShowStat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.x2_5,
      children: [
        for (final stat in stats)
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.fillStrong,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: ConstrainedBox(
                // Figma CardLarge 기본형의 집계 칸은 높이 67, 글자 확대 시에는 늘어난다.
                constraints: const BoxConstraints(minHeight: 67),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x3,
                    AppSpacing.x3,
                    AppSpacing.x3,
                    AppSpacing.x2,
                  ),
                  child: _Stat(stat: stat),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// d-day 입장 현황: 회색 띠 하나에 칸을 나란히 (Figma `Notice`).
class _StatPanel extends StatelessWidget {
  const _StatPanel({required this.stats});

  final List<HomeShowStat> stats;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.fillStrong,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x2,
          vertical: AppSpacing.x3,
        ),
        child: Row(
          spacing: AppSpacing.x2,
          children: [
            for (final stat in stats)
              Expanded(child: _Stat(stat: stat, day: true)),
          ],
        ),
      ),
    );
  }
}

/// 숫자 칸 하나: 위는 설명, 아래는 값.
class _Stat extends StatelessWidget {
  const _Stat({required this.stat, this.day = false});

  final HomeShowStat stat;
  final bool day;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: day ? AppSpacing.x1_5 : AppSpacing.x2_5,
      children: [
        Text(
          stat.label,
          textAlign: day ? TextAlign.center : TextAlign.start,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: (day ? textStyles.caption1Regular : textStyles.caption1Medium)
              .copyWith(
                height: day ? kTextHeightNone : AppLineHeight.caption1,
                color: colors.labelNeutral,
              ),
        ),
        Tooltip(
          // 좁은 칸에서 생략된 일정·인원도 길게 누르면 모두 확인할 수 있다.
          message: stat.value,
          excludeFromSemantics: true,
          child: Text(
            stat.value,
            textAlign: day ? TextAlign.center : TextAlign.start,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (day ? textStyles.body1SemiBold : textStyles.title2SemiBold)
                .copyWith(height: kTextHeightNone, color: colors.labelNormal),
          ),
        ),
      ],
    );
  }
}

/// ticket의 함께 공연하는 밴드 (Figma `ProfileWrap`). 칸이 많으면 다음 줄로 넘긴다.
class _Bands extends StatelessWidget {
  const _Bands({
    required this.title,
    required this.bands,
    required this.openSlotLabel,
  });

  final String? title;
  final List<HomeShowBand> bands;
  final String? openSlotLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        if (title case final title?)
          Text(
            title,
            style: context.textStyles.body1Medium.copyWith(
              color: context.colors.labelNormal,
            ),
          ),
        Wrap(
          spacing: AppSpacing.x2_5,
          runSpacing: AppSpacing.x2_5,
          children: [
            for (final band in bands)
              _BandSlot(label: band.name, image: band.image),
            if (openSlotLabel case final label?)
              _BandSlot(label: label, open: true),
          ],
        ),
      ],
    );
  }
}

/// 밴드 한 칸 (Figma `Profile`). [open]이면 참여 팀 이미지 대신 추가 아이콘을 표시한다.
class _BandSlot extends StatelessWidget {
  const _BandSlot({required this.label, this.image, this.open = false});

  final String label;
  final ImageProvider? image;
  final bool open;

  static const _width = 42.0; // Figma: 한 칸 폭
  static const _avatarSize = 40.0; // Figma: 프로필 크기
  static const _addIconSize = 18.0; // Figma: 빈 자리 add 아이콘

  // Figma: 프로필 모서리 15 → 16
  static const _radius = AppRadius.xl;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: _width,
      child: Column(
        spacing: AppSpacing.x1_5,
        children: [
          SizedBox.square(
            dimension: _avatarSize,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: open ? colors.fillStrong : colors.fillEmphasis,
                borderRadius: BorderRadius.circular(_radius),
                image: switch (image) {
                  final image? => DecorationImage(
                    image: _thumbnail(context, image, _avatarSize),
                    fit: BoxFit.cover,
                    onError: (_, _) {}, // 이미지가 없어도 팀 이름과 자리를 유지한다.
                  ),
                  null => null,
                },
              ),
              child: open
                  ? Center(
                      child: AppIcon(
                        AppIcons.add,
                        size: _addIconSize,
                        color: colors.iconNormal,
                      ),
                    )
                  : null,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textStyles.tag2.copyWith(
              color: open ? colors.labelNormal : colors.labelNeutral,
            ),
          ),
        ],
      ),
    );
  }
}
