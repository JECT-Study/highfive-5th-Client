import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../shared/widgets/app_bottom_nav_bar.dart';
import '../shared/widgets/app_icon.dart';

/// 하단 탭 4개(홈·팀 모집·메시지·마이페이지)를 감싸는 화면.
/// `StatefulShellRoute`가 탭마다 내비게이션 스택을 따로 유지한다. 탭 순서는 router.dart의 branches 순서와 같다.
class MainShell extends StatelessWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
    this.onReselectHome,
  });

  final StatefulNavigationShell navigationShell;

  /// 명시적으로 켠 dev 공연 데모의 내부 화면을 홈으로 되돌린다.
  final VoidCallback? onReselectHome;

  /// 순서 = router.dart의 branches 순서.
  static const tabs = <AppBottomNavItem>[
    // Figma 3343:37002 (QA "하단 GNB 이걸로 통일").
    (icon: AppIcons.navHome, label: '홈'),
    (icon: AppIcons.navSearch, label: '팀 모집'),
    (icon: AppIcons.navChat, label: '채팅'),
    (icon: AppIcons.navMy, label: '마이 페이지'),
  ];

  void _onTap(int index) {
    if (index == 0 && navigationShell.currentIndex == 0) {
      onReselectHome?.call();
    }
    // 지금 탭을 다시 누르면 그 탭의 첫 화면으로 돌아간다.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNavBar(
        items: tabs,
        currentIndex: navigationShell.currentIndex,
        onTap: _onTap,
      ),
    );
  }
}
