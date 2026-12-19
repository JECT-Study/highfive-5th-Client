import 'package:flutter/widgets.dart';

import '../theme/app_component_tokens.dart';
import '../theme/app_spacing.dart';

/// 키보드 위에 헤더, 입력칸, 하단 버튼을 함께 표시하기 어려운지 확인한다.
/// Scaffold가 키보드 높이를 소비하기 전 화면의 context로 호출한다.
bool hasCompactKeyboardLayout(BuildContext context) {
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  if (keyboard == 0) return false;

  final height =
      MediaQuery.sizeOf(context).height -
      MediaQuery.paddingOf(context).top -
      keyboard;
  // 커서가 보이도록 입력칸 위아래의 기본 스크롤 여백도 남긴다.
  const field = AppInputTokens.height + 2 * AppSpacing.x5;
  const actions = AppButtonTokens.largeHeight + 2 * AppSpacing.x2;
  return height < AppTopBarTokens.height + field + actions;
}
