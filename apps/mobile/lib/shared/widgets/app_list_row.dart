import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_typography.dart';

/// Figma `ListRow`. 설정·메뉴 목록 한 줄. 앞 아이콘([leading])과 뒤 요소([trailing]: 화살표, 토글 등)는 선택.
/// [destructive]면 글자와 앞 아이콘을 빨갛게 보인다 (예: 내보내기).
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.enabled = true,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  /// false면 누를 수 없는 메뉴로 표시하고 화면 읽기에도 비활성 상태를 알린다.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = !enabled
        ? colors.labelAlternative
        : destructive
        ? colors.statusDestructive
        : colors.labelNormal;
    final row = InkWell(
      onTap: enabled ? onTap : null,
      child: SizedBox(
        height: AppListRowTokens.height,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppListRowTokens.paddingX,
          ),
          child: Row(
            spacing: AppListRowTokens.gap,
            children: [
              if (leading != null)
                IconTheme.merge(
                  data: IconThemeData(
                    color: color,
                    size: AppListRowTokens.iconSize,
                  ),
                  child: SizedBox.square(
                    dimension: AppListRowTokens.iconSize,
                    child: leading,
                  ),
                ),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.title2SemiBold.copyWith(
                    color: color,
                  ),
                ),
              ),
              if (trailing != null)
                SizedBox(
                  width: AppListRowTokens.trailingWidth,
                  child: Center(child: trailing),
                ),
            ],
          ),
        ),
      ),
    );
    if (enabled) return row;
    return Semantics(
      label: title,
      button: true,
      enabled: false,
      excludeSemantics: true,
      child: row,
    );
  }
}
