import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';

/// 신청 링크를 발급하기 전 운영자가 확인하는 관객 화면.
class TicketPreviewScaffold extends StatefulWidget {
  const TicketPreviewScaffold({
    super.key,
    required this.body,
    required this.submitLabel,
    required this.onConfirm,
  });

  final Widget body;
  final String submitLabel;
  final Future<void> Function() onConfirm;

  @override
  State<TicketPreviewScaffold> createState() => _TicketPreviewScaffoldState();
}

class _TicketPreviewScaffoldState extends State<TicketPreviewScaffold> {
  bool _submitting = false;

  Future<void> _confirm() async {
    if (_submitting || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => _submitting = true);
    try {
      await widget.onConfirm();
    } finally {
      // 성공·실패 결과는 개설/재개설을 요청한 티켓 관리 화면이 표시한다.
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: Scaffold(
      appBar: AppTopBar(
        title: '미리 보기',
        leading: AppIconButton(
          key: const ValueKey('ticketCreate_previous'),
          tooltip: '이전 단계로',
          icon: const AppIcon(AppIcons.chevronLeft),
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(child: widget.body),
      ),
      bottomNavigationBar: ColoredBox(
        color: context.colors.fillNormal,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x3,
              AppSpacing.x5,
              AppSpacing.x2_5,
            ),
            child: AppButton(
              key: const ValueKey('ticketCreate_submit'),
              label: widget.submitLabel,
              loading: _submitting,
              onPressed: _submitting ? null : _confirm,
            ),
          ),
        ),
      ),
    ),
  );
}
