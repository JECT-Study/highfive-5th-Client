import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';

/// 운영 화면과 합성 시나리오 조작을 구분한다. 닫힌 상태에는 조작 위젯을 붙이지 않는다.
class EntryDevCasesPanel extends StatefulWidget {
  const EntryDevCasesPanel({super.key, required this.child});

  final Widget child;

  @override
  State<EntryDevCasesPanel> createState() => _EntryDevCasesPanelState();
}

class _EntryDevCasesPanelState extends State<EntryDevCasesPanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Divider(color: context.colors.lineNormal),
        Semantics(
          expanded: _expanded,
          child: AppButton(
            key: const ValueKey('entry_dev_cases_toggle'),
            label: 'DEV · 합성 사례 ${_expanded ? '접기' : '펼치기'}',
            variant: AppButtonVariant.weak,
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            onPressed: () => setState(() => _expanded = !_expanded),
          ),
        ),
        if (_expanded)
          KeyedSubtree(
            key: const ValueKey('entry_dev_cases_panel'),
            child: widget.child,
          ),
      ],
    );
  }
}
