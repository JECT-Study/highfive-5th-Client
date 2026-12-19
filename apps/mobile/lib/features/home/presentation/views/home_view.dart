import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/highfive_brand_mark.dart';
import '../../../../shared/widgets/home/home_action_button.dart';

/// 하단 탭 홈. 진행 중인 내 공연의 운영 카드와 모집 중인 공연은 라우터가 연결한다.
///
/// 공연 만들기·팀 모집·알림·설정은 다른 기능이라 이 화면이 직접 열지 않고 라우터가 콜백으로 연결한다.
/// 새 소식은 홈에 쌓지 않고 상단 종이 여는 알림 화면에 모은다.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.onCreateConcert,
    required this.onFindRecruitments,
    required this.onOpenNotifications,
    required this.onOpenSettings,
    this.hasUnreadNotifications = false,
    this.operations,
    this.concerts,
    this.band,
    this.onRefresh,
    this.recruiting,
  });

  /// "공연 열고 팀 모집하기". 라우터가 공연 만들기로 연결한다.
  final VoidCallback onCreateConcert;

  /// "모집 중인 공연 찾기". 라우터가 팀 모집 탭으로 연결한다.
  final VoidCallback onFindRecruitments;

  /// 상단 종 (Figma 1371:4522 `Top`). 라우터가 알림 화면으로 연결한다.
  final VoidCallback onOpenNotifications;

  /// 상단 톱니. 라우터가 설정 화면으로 연결한다.
  final VoidCallback onOpenSettings;

  /// 안 읽은 알림이 있으면 종 오른쪽 위에 점을 찍는다. 라우터가 서버 안 읽은 수로 채운다.
  final bool hasUnreadNotifications;
  // 개발 미리보기는 기존 진입 버튼 아래에 합성 데이터를 표시한다.
  final Widget? operations;
  final Widget? concerts;
  final Widget? band;
  final RefreshCallback? onRefresh;

  /// `지금 팀을 모집 중인 공연`(HomeRecruitingSection). 카드가 화면 끝까지 넘어가도록 좌우 여백 없이 맨 아래에 둔다.
  /// 라우터가 이동 콜백을 채워 넣는다.
  final Widget? recruiting;

  static const createConcertKey = ValueKey('home_createConcert');
  static const findRecruitmentsKey = ValueKey('home_findRecruitments');
  static const notificationsKey = ValueKey('home_notifications');
  static const settingsKey = ValueKey('home_settings');
  static const unreadDotKey = ValueKey('home_notificationsUnread');

  // 같은 홈의 빈 화면과 진행 중인 공연 모두 22 Bold, 행간 1.4를 사용한다.
  static TextStyle headlineStyle(BuildContext context) =>
      context.textStyles.headBold.copyWith(
        fontSize: _Draft.headlineSize,
        height: _Draft.headlineHeight,
        color: context.colors.labelNormal,
      );

  /// 명세 없음: Figma 홈 상단에 점이 없어 알림 목록의 안 읽음 점(지름 7, accentStrong)을 종 오른쪽 위에 둔다.
  static const _unreadDotSize = 7.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        leading: const _ServiceLogo(),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconButton(
              key: notificationsKey,
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const AppIcon(AppIcons.bell),
                  if (hasUnreadNotifications)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        key: unreadDotKey,
                        width: _unreadDotSize,
                        height: _unreadDotSize,
                        decoration: BoxDecoration(
                          color: context.colors.accentStrong,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              tooltip: hasUnreadNotifications ? '알림, 안 읽은 알림 있음' : '알림',
              onPressed: onOpenNotifications,
            ),
            AppIconButton(
              key: settingsKey,
              icon: const AppIcon(AppIcons.settings),
              tooltip: '설정',
              onPressed: onOpenSettings,
            ),
          ],
        ),
      ),
      body: SafeArea(top: false, child: _content(context)),
    );
  }

  Widget _content(BuildContext context) {
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        top: concerts == null ? AppSpacing.x3_5 : AppSpacing.x2_5,
        bottom: AppSpacing.x5,
      ),
      children: [
        concerts ??
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '함께 무대에 오를 밴드를 찾고,\n티켓까지 한 번에 팔아요',
                    style: headlineStyle(context),
                  ),
                  const SizedBox(height: AppSpacing.x4),
                  Row(
                    spacing: AppSpacing.x2,
                    children: [
                      Expanded(
                        child: HomeActionButton(
                          key: createConcertKey,
                          label: '공연 열고\n팀 모집하기',
                          onPressed: onCreateConcert,
                        ),
                      ),
                      Expanded(
                        child: HomeActionButton(
                          key: findRecruitmentsKey,
                          label: '모집 중인\n공연 찾기',
                          type: HomeActionButtonType.search,
                          onPressed: onFindRecruitments,
                        ),
                      ),
                    ],
                  ),
                  ?operations,
                ],
              ),
            ),
        ?band,
        ?recruiting,
      ],
    );
    final refresh = onRefresh;
    return refresh == null
        ? content
        : RefreshIndicator.adaptive(onRefresh: refresh, child: content);
  }
}

/// 홈 상단의 브랜드 심볼과 워드마크. 스크린 리더는 브랜드 이름을 한 번만 읽는다.
class _ServiceLogo extends StatelessWidget {
  const _ServiceLogo();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ExcludeSemantics(
          child: SizedBox.square(
            dimension: AppTopBarTokens.iconButtonSize,
            child: Center(
              child: SizedBox.square(
                dimension: AppTopBarTokens.iconSize,
                child: FittedBox(child: HighfiveBrandMark()),
              ),
            ),
          ),
        ),
        HighfiveWordmark(
          color: context.colors.labelNormal,
          fontSize: context.textStyles.title2Bold.fontSize!,
        ),
      ],
    );
  }
}

/// Figma 홈 화면 값 중 토큰에 없는 것 (docs/design-tokens.md "Figma 화면과 어긋난 값").
/// 디자이너가 확인하면 토큰으로 바꾸고 지운다.
abstract final class _Draft {
  static const headlineSize = 22.0; // 위쪽 문구 22 Bold (가장 가까운 토큰 Head(B) 24)
  static const headlineHeight = 1.4; // 위쪽 문구 행간 (Head(B)는 1.3)
}
