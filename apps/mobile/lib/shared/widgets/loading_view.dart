import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_skeleton.dart';

/// 화면 데이터를 기다리는 동안 보이는 표시 (pr-checklist A5).
/// 기본 생성자는 가운데 진행 표시이고, 이름 있는 생성자는 불러올 내용의 모양을 미리 그리는 스켈레톤이다.
/// 어느 화면에서나 같은 모양으로 쓰고, 화면마다 새로 그리지 않는다.
class LoadingView extends StatelessWidget {
  /// 가운데 진행 표시. 내용의 모양을 미리 알 수 없는 곳(폼 선택지 대기 등)에 쓴다.
  const LoadingView({super.key})
    : _shape = _LoadingShape.spinner,
      padding = EdgeInsets.zero,
      count = 0,
      height = 0;

  /// 프로필 사진과 글 두 줄짜리 목록.
  const LoadingView.avatarList({
    super.key,
    this.padding = pagePadding,
    this.count = 6,
  }) : _shape = _LoadingShape.avatarList,
       height = 0;

  /// 포스터와 글 세 줄짜리 목록.
  const LoadingView.posterList({
    super.key,
    this.padding = pagePadding,
    this.count = 5,
  }) : _shape = _LoadingShape.posterList,
       height = 0;

  /// 글쓴이 줄과 본문 세 줄짜리 카드 목록.
  const LoadingView.cardList({
    super.key,
    this.padding = pagePadding,
    this.count = 4,
  }) : _shape = _LoadingShape.cardList,
       height = 0;

  /// 큰 포스터, 제목, 정보 줄이 있는 상세 머리.
  const LoadingView.detail({super.key, this.padding = pagePadding})
    : _shape = _LoadingShape.detail,
      count = 0,
      height = 0;

  /// 요약 카드 한 장.
  const LoadingView.card({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
    this.height = _cardHeight,
  }) : _shape = _LoadingShape.card,
       count = 0;

  /// 화면 본문에 바로 놓일 때의 기본 여백. 이미 여백이 있는 부모 안에서는 [EdgeInsets.zero]를 넘긴다.
  static const pagePadding = EdgeInsets.symmetric(
    horizontal: AppSpacing.x5,
    vertical: AppSpacing.x4,
  );

  static const _avatarSize = 44.0; // 목록 줄의 프로필 자리 (HomeListRow 44)
  static const _posterWidth = 109.0; // ShowListItem 포스터 폭
  static const _posterHeight = 86.0; // AppBandCard 포스터 높이
  static const _profileSize = 32.0; // 피드 글쓴이 사진
  static const _bannerHeight = 180.0; // ShowHeader 큰 포스터 높이
  static const _labelWidth = 40.0; // ShowHeader 날짜·시간·장소 칸 폭
  static const _cardHeight = 120.0; // 요약 카드 한 장의 대략 높이
  static const _detailInfoRows = 4; // 상세 머리의 정보 줄 수

  final _LoadingShape _shape;

  /// 스켈레톤의 바깥 여백. 진행 표시는 쓰지 않는다.
  final EdgeInsetsGeometry padding;

  /// 목록 모양(avatarList·posterList·cardList)의 줄 수. 다른 모양은 쓰지 않는다.
  final int count;

  /// card 모양의 높이. 다른 모양은 쓰지 않는다.
  final double height;

  @override
  Widget build(BuildContext context) {
    // 진행 표시와 card는 글자 스타일을 쓰지 않으므로 처음 쓰는 모양에서만 테마 확장을 읽는다.
    late final styles = context.textStyles;
    return switch (_shape) {
      _LoadingShape.spinner => Center(
        child: CircularProgressIndicator(
          color: context.colors.labelAlternative,
        ),
      ),
      _LoadingShape.avatarList => _frame(
        AppSpacing.x5,
        List.filled(
          count,
          Row(
            spacing: AppSpacing.x3,
            children: [
              const AppSkeletonBox.circle(size: _avatarSize),
              Expanded(
                child: _column(AppSpacing.x1, [
                  AppSkeletonLine(style: styles.body1SemiBold, widthFactor: .5),
                  AppSkeletonLine(
                    style: styles.caption1Regular,
                    widthFactor: .8,
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
      _LoadingShape.posterList => _frame(
        AppSpacing.x2_5,
        List.filled(
          count,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.x3,
            children: [
              const AppSkeletonBox(width: _posterWidth, height: _posterHeight),
              Expanded(
                child: _column(AppSpacing.x1, [
                  AppSkeletonLine(style: styles.body1SemiBold, widthFactor: .7),
                  AppSkeletonLine(
                    style: styles.caption1Regular,
                    widthFactor: .5,
                  ),
                  AppSkeletonLine(
                    style: styles.caption1Regular,
                    widthFactor: .4,
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
      _LoadingShape.cardList => _frame(
        AppSpacing.x6,
        List.filled(
          count,
          _column(AppSpacing.x3, [
            Row(
              spacing: AppSpacing.x2,
              children: [
                const AppSkeletonBox.circle(size: _profileSize),
                Expanded(
                  child: AppSkeletonLine(
                    style: styles.caption1Regular,
                    widthFactor: .3,
                  ),
                ),
              ],
            ),
            _column(AppSpacing.x1, [
              AppSkeletonLine(style: styles.body1Regular),
              AppSkeletonLine(style: styles.body1Regular, widthFactor: .9),
              AppSkeletonLine(style: styles.body1Regular, widthFactor: .6),
            ]),
          ]),
        ),
      ),
      _LoadingShape.detail => _frame(AppSpacing.x5, [
        const AppSkeletonBox(height: _bannerHeight, radius: AppRadius.md),
        _column(AppSpacing.x1, [
          AppSkeletonLine(style: styles.head, widthFactor: .6),
          AppSkeletonLine(style: styles.body1Regular, widthFactor: .4),
        ]),
        _column(
          AppSpacing.x2,
          List.filled(
            _detailInfoRows,
            Row(
              spacing: AppSpacing.x3,
              children: [
                SizedBox(
                  width: _labelWidth,
                  child: AppSkeletonLine(style: styles.caption1Regular),
                ),
                Expanded(
                  child: AppSkeletonLine(
                    style: styles.body1Regular,
                    widthFactor: .6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
      _LoadingShape.card => _frame(0, [
        AppSkeletonBox(height: height, radius: AppRadius.xl),
      ]),
    };
  }

  // 스켈레톤 변형의 공통 틀. 높이가 정해진 부모에서는 넘치는 줄을 잘라 overflow가 없고,
  // 높이가 무한인 부모(목록 안)에서는 내용 높이만 차지하며,
  // SliverFillRemaining(hasScrollBody: false)가 요구하는 intrinsic 높이를 줄 수 있다.
  // LayoutBuilder는 intrinsic을 지원하지 않아 쓰지 않는다.
  // primary: false라서 화면의 PrimaryScrollController를 가져가지 않고, 스스로 스크롤하지도 않는다.
  Widget _frame(double spacing, List<Widget> children) => AppSkeleton(
    child: SingleChildScrollView(
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      child: _column(spacing, children),
    ),
  );

  /// 폭을 채워 세로로 쌓는 묶음. 공통 틀과 줄 안의 글 묶음이 같이 쓴다.
  static Widget _column(double spacing, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: spacing,
    children: children,
  );
}

enum _LoadingShape { spinner, avatarList, posterList, cardList, detail, card }
