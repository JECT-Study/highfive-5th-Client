import 'dart:math' as math;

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
import '../thumbnail_image.dart';

/// 숫자 칸 하나 (예: 신청 30, 입장 예정 70명).
typedef HomeShowStat = ({String label, String value});

/// 함께 공연하는 밴드 하나. image가 없으면 회색 자리를 그린다.
typedef HomeShowBand = ({String name, ImageProvider? image});

/// Figma `CardLarge`의 `Property 1`: default → summary, ticket → ticket, d-day → dDay.
/// add는 생김새가 전혀 달라 [HomeShowAddCard]로 나눴다.
enum HomeShowCardType { summary, ticket, dDay }

/// 홈 가로 목록이 현재·옆·추가 카드에 같은 높이를 주는 범위.
/// 목록 밖(단독 갤러리 등)의 카드는 각자의 기본 크기를 쓴다.
/// 높이는 LiveHomeCarousel이 이 파일의 글자 줄(당일 카드, 한 줄로 줄인 밴드 목록)로 계산한다.
/// 아래 변형의 줄을 바꾸면 그 공식도 함께 고친다.
/// 이 높이는 최소 높이다. 선택한 카드의 실제 응답이 더 필요하면 그 카드만 늘어나 넘치거나 잘리지 않는다.
class HomeShowCardExtent extends InheritedWidget {
  const HomeShowCardExtent({
    super.key,
    required this.height,
    required super.child,
  });

  final double height;

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeShowCardExtent>()?.height;

  @override
  bool updateShouldNotify(HomeShowCardExtent oldWidget) =>
      height != oldWidget.height;
}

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
    this.selling = false,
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

  static const height = 302.0; // Figma 3300:100520. 네 변형이 모두 같은 높이다.
  // Figma CardLarge 폭 335, 내용 폭 305. 카드 바깥 여백에서 카드 간격 절반을 뺀 값이다.
  static const horizontalInset = AppSpacing.x5 - AppSpacing.x2_5 / 2;

  /// 진한 태그 (예: 티켓 판매 중, 공연 당일).
  final String statusLabel;
  final String title;
  final HomeShowCardType type;

  /// 요약 카드가 지금 판매 중인지. 멈추거나 마감된 공연은 태그 색으로 구별한다.
  final bool selling;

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
    final extent = HomeShowCardExtent.maybeOf(context);
    final day = type == HomeShowCardType.dDay;
    final hasPoster = !day;
    // Figma 3300:100520·100675·100858: 판매 전·판매 중·공연 당일 태그는 모두 초록이다.
    final green = selling || type != HomeShowCardType.summary;
    final Widget? body = switch (type) {
      HomeShowCardType.summary when stats.isNotEmpty => _StatBoxes(
        stats: stats,
      ),
      HomeShowCardType.ticket
          when bandsTitle != null ||
              bands.isNotEmpty ||
              openSlotLabel != null =>
        _Bands(
          title: bandsTitle,
          bands: bands,
          openSlotLabel: openSlotLabel,
          singleRow: extent != null,
        ),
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
              // 홈 가로 목록에서는 같이 쓰는 높이를 최소로 두고, 실제 내용이 더 필요하면 그만큼
              // 늘어나 동작이 잘리지 않는다. 목록 밖에서는 집계를 기다리는 동안에도 기본 카드의 높이를 유지한다.
              constraints: BoxConstraints(
                minHeight:
                    extent ??
                    (body == null && primaryLabel == null ? height : 0),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: horizontalInset,
                vertical: AppSpacing.x4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                // 같은 높이에서 남는 자리는 본문 아래에 두고 일정·동작은 카드 아래쪽에 붙인다.
                // 본문은 제 높이만 쓰므로 집계 칸·밴드 줄이 남는 자리까지 늘어나지 않는다.
                mainAxisAlignment: extent == null
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.spaceBetween,
                spacing: AppSpacing.x4,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x4,
                    children: [
                      Row(
                        spacing: AppSpacing.x3_5,
                        children: [
                          if (hasPoster)
                            _Poster(
                              image: poster,
                              size: type == HomeShowCardType.summary
                                  ? _Poster.large
                                  : _Poster.small,
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              // 당일 카드의 배지와 제목 간격은 Figma 2217:123833의 11이다.
                              spacing: hasPoster
                                  ? AppSpacing.x4
                                  : AppTagTokens.squarePaddingY +
                                        AppSpacing.x1_5,
                              children: [
                                Wrap(
                                  spacing: AppSpacing.x1_5,
                                  runSpacing: AppSpacing.x1,
                                  children: [
                                    AppTag(
                                      label: statusLabel,
                                      backgroundColor: green
                                          ? AppColors
                                                .concertDark
                                                .primaryTintSurface
                                          : colors.entryAvailableSurface,
                                      foregroundColor: green
                                          ? AppColors.concertDark.accentText
                                          : colors.entryAvailableLabel,
                                      size: AppTagSize.medium,
                                    ),
                                    if (roleLabel case final role?)
                                      AppTag(
                                        label: role,
                                        size: AppTagSize.medium,
                                      ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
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
                    ],
                  ),
                  if (nextSchedule != null ||
                      secondaryLabel != null ||
                      primaryLabel != null ||
                      applicationNotice != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x4,
                      children: [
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
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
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

  static const minHeight = HomeShowCard.height; // Figma 3300:100521 추가 카드
  static const _paddingY = AppSpacing.x4_5; // Figma: 위아래 여백

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final extent = HomeShowCardExtent.maybeOf(context);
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
            // 홈 가로 목록에서는 같이 쓰는 높이를 따르고, 글자가 더 필요하면 늘어난다.
            constraints: BoxConstraints(minHeight: extent ?? minHeight),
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

/// 포스터 자리 (Figma `Image`). 이미지가 없으면 회색 둥근 네모.
class _Poster extends StatelessWidget {
  const _Poster({required this.image, required this.size});

  final ImageProvider? image;
  final Size size;

  static const large = Size(124, 155); // Figma 3300:100520 판매 중
  static const small = Size(80, 100); // Figma 3300:100675 판매 전

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('homeShowCard_poster'),
      width: size.width,
      height: size.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.fillStrong,
        borderRadius: BorderRadius.circular(AppRadius.md),
        image: switch (image) {
          final image? => DecorationImage(
            image: thumbnailImage(context, image, size.height),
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
                // Figma 3300:100520의 집계 칸은 높이 99, 글자 확대 시에는 늘어난다.
                constraints: const BoxConstraints(minHeight: 99),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.x3),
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
      child: ConstrainedBox(
        // Figma 3300:100858 입장 현황의 높이. 글자가 커지면 늘어난다.
        constraints: const BoxConstraints(minHeight: 68),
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
    // 요약 칸은 시안처럼 설명을 위, 값을 아래에 붙인다. 최소 높이보다 글자가 크면 그만큼 늘어난다.
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
/// 홈 가로 목록 안([singleRow])에서는 한 줄만 보여 카드 안에서 스크롤하지 않는다.
class _Bands extends StatelessWidget {
  const _Bands({
    required this.title,
    required this.bands,
    required this.openSlotLabel,
    required this.singleRow,
  });

  final String? title;
  final List<HomeShowBand> bands;
  final String? openSlotLabel;
  final bool singleRow;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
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
        if (singleRow)
          LayoutBuilder(builder: (_, constraints) => _row(constraints.maxWidth))
        else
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

  // 칸 폭과 칸 간격으로 이 폭의 한 줄에 들어가는 칸 수를 센다. 모집 칸은 맨 끝에 남기고,
  // 팀이 넘치면 마지막 팀 칸 자리에 남은 팀 수를 둔다. 전체 명단은 카드를 눌러 공연에서 본다.
  Widget _row(double width) {
    final capacity =
        (width + AppSpacing.x2_5) ~/ (_BandSlot._width + AppSpacing.x2_5);
    final teamSlots = capacity - (openSlotLabel == null ? 0 : 1);
    final shown = bands.length > teamSlots
        ? math.max(0, teamSlots - 1)
        : bands.length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x2_5,
      children: [
        for (final band in bands.take(shown))
          _BandSlot(label: band.name, image: band.image),
        if (shown < bands.length) _BandSlot.more(bands.length - shown),
        if (openSlotLabel case final label?)
          _BandSlot(label: label, open: true),
      ],
    );
  }
}

/// 밴드 한 칸 (Figma `Profile`). [open]이면 참여 팀 이미지 대신 추가 아이콘을 표시한다.
class _BandSlot extends StatelessWidget {
  const _BandSlot({required this.label, this.image, this.open = false})
    : hidden = null;

  /// 한 줄에 다 보이지 않는 팀 수. 사진 자리에 +N을 보이고 화면 낭독기는 '외 N팀'으로 읽는다.
  const _BandSlot.more(int this.hidden)
    : label = '외 $hidden팀',
      image = null,
      open = false;

  final String label;
  final ImageProvider? image;
  final bool open;
  final int? hidden;

  static const _width = 42.0; // Figma: 한 칸 폭
  static const _avatarSize = 40.0; // Figma: 프로필 크기
  static const _addIconSize = 18.0; // Figma: 빈 자리 add 아이콘

  // Figma: 프로필 모서리 15 → 16
  static const _radius = AppRadius.xl;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hidden = this.hidden;
    final slot = SizedBox(
      width: _width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
                    image: thumbnailImage(context, image, _avatarSize),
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
                  : switch (hidden) {
                      // 글자를 키워도 칸 밖으로 잘리지 않게 칸 안에 맞춰 줄인다.
                      final count? => Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '+$count',
                            style: context.textStyles.tag2.copyWith(
                              color: colors.labelNeutral,
                            ),
                          ),
                        ),
                      ),
                      null => null,
                    },
            ),
          ),
          if (hidden == null)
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
    return hidden == null
        ? slot
        : Semantics(
            label: label,
            child: ExcludeSemantics(child: slot),
          );
  }
}
