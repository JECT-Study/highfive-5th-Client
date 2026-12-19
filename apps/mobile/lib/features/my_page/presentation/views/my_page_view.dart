import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_tab_list.dart';

/// 마이페이지 탭 (Figma `내 활동` · `저장한 공고`, 1439:10778).
enum MyPageTab { activity, savedPosts }

/// 하단 탭 마이페이지 첫 화면. 제목 아래 내 프로필, 그 아래 탭이다 (Figma 2216:138491).
/// 로그아웃은 설정 화면에만 있다.
class MyPageView extends StatefulWidget {
  const MyPageView({
    super.key,
    this.profile,
    this.activity,
    this.savedPosts,
    this.initialTab = MyPageTab.activity,
  });

  /// 제목과 탭 사이의 내 프로필 (인증 기능의 프로필 영역). 라우터가 넣는다.
  final Widget? profile;

  /// '내 활동'에 들어갈 다른 기능의 섹션 (예: 내 공연). 라우터가 넣는다.
  final Widget? activity;

  /// '저장한 공고' 탭 내용 (팀 모집 기능의 찜 목록). 라우터가 넣는다. null이면 탭 없이 내 활동만 보인다.
  final Widget? savedPosts;

  /// 처음 보일 탭. 주소가 바뀌어 값이 바뀌면 그 탭으로 옮긴다 (팀 모집 탭의 저장 아이콘).
  final MyPageTab initialTab;

  static const tabListKey = ValueKey('myPage_tabs');

  @override
  State<MyPageView> createState() => _MyPageViewState();
}

class _MyPageViewState extends State<MyPageView> {
  late var _tab = widget.initialTab;

  @override
  void didUpdateWidget(MyPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final savedPosts = widget.savedPosts;
    final tab = savedPosts == null ? MyPageTab.activity : _tab;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x4,
                AppSpacing.x4,
                AppSpacing.x4,
                AppSpacing.x2,
              ),
              child: Text('마이페이지', style: context.textStyles.head),
            ),
            if (widget.profile case final profile?)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x4,
                  AppSpacing.x2,
                  AppSpacing.x4,
                  AppSpacing.x3,
                ),
                child: profile,
              ),
            if (savedPosts != null)
              AppTabList(
                key: MyPageView.tabListKey,
                labels: const ['내 활동', '저장한 공고'],
                selectedIndex: tab.index,
                onSelected: (index) =>
                    setState(() => _tab = MyPageTab.values[index]),
              ),
            Expanded(
              child: switch (tab) {
                MyPageTab.activity => _Activity(activity: widget.activity),
                MyPageTab.savedPosts => savedPosts!,
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 내 활동: 다른 기능의 섹션 (내 밴드·내 공연).
class _Activity extends StatelessWidget {
  const _Activity({required this.activity});

  final Widget? activity;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(AppSpacing.x4),
    child: SizedBox(width: double.infinity, child: activity),
  );
}
