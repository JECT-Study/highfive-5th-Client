import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/message/report_item.dart';
import '../../models/chat_report_reason.dart';
import '../view_models/chat_moderation_view_model.dart';
import 'chat_status.dart';

typedef _Report = ({ChatReportReason reason, String? detail});

/// 신고 사유를 고르게 한 뒤 서버에 신고한다 (Figma 신고 시트 2654:45300과 같은 구성).
/// 신고한 사실은 상대에게 알리지 않고, 접수되면 "신고가 접수됐어요." 안내만 띄운다.
Future<void> reportChatRoom(
  BuildContext context,
  WidgetRef ref, {
  required String roomId,
  required bool Function() isCurrentRoom,
}) async {
  final picked = await showAppBottomSheet<_Report>(
    context,
    scrollable: true,
    backgroundColor: context.colors.fillNormal,
    builder: (_) => const _ReportSheet(),
  );
  if (picked == null || !context.mounted || !isCurrentRoom()) return;
  final moderation = chatModerationProvider(roomId);
  final reported = await ref
      .read(moderation.notifier)
      .report(picked.reason, detail: picked.detail);
  if (!context.mounted || !isCurrentRoom()) return;
  showAppToast(
    context,
    reported
        ? '신고가 접수됐어요.'
        : chatFailureMessage(
            ref.read(moderation).error,
            fallback: '신고하지 못했어요. 다시 시도해 주세요.',
          ),
  );
}

String _label(ChatReportReason reason) => switch (reason) {
  ChatReportReason.spamAd => '스팸, 광고',
  ChatReportReason.abuseHarassment => '욕설, 괴롭힘',
  ChatReportReason.obsceneViolent => '음란, 폭력',
  ChatReportReason.impersonation => '사칭',
  ChatReportReason.etc => '기타',
};

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  ChatReportReason? _reason;
  final _detail = TextEditingController();

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x7_5,
    children: [
      const AppModalHeader(
        title: '이 채팅방에 어떤 문제가 있었나요?',
        subtitle: '해당하는 항목을 하나 선택해 주세요.',
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2_5,
        children: [
          for (final reason in ChatReportReason.values)
            ReportItem(
              key: ValueKey('chat_report_reason_${reason.name}'),
              label: _label(reason),
              selected: _reason == reason,
              onTap: () => setState(() => _reason = reason),
              reasonController: reason == ChatReportReason.etc ? _detail : null,
              reasonHintText: '(필수)구체적인 사유를 자세히 적어 주세요.',
              reasonMaxLength: ChatReportReason.detailMaxLength,
              reasonLength: (text) =>
                  ChatReportReason.normalizedDetail(text).length,
            ),
        ],
      ),
      ValueListenableBuilder(
        valueListenable: _detail,
        builder: (context, value, _) {
          final reason = _reason;
          final prepared = reason?.prepareDetail(value.text);
          return AppButton(
            key: const ValueKey('chat_report_submit'),
            label: '신고 제출',
            onPressed: reason == null || prepared?.failure != null
                ? null
                : () => Navigator.pop<_Report>(context, (
                    reason: reason,
                    detail: prepared?.detail,
                  )),
          );
        },
      ),
    ],
  );
}
