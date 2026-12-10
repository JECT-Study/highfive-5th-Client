import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/sdk/mail_composer.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/message/report_item.dart';
import '../../models/chat_room.dart';

enum _ReportReason {
  spam('스팸, 광고'),
  abuse('욕설, 괴롭힘'),
  explicit('음란, 폭력'),
  impersonation('사칭'),
  other('기타');

  const _ReportReason(this.label);
  final String label;
}

/// 신고 API가 생기기 전에는 운영팀 수신 메일의 초안까지만 작성한다.
/// 메시지·닉네임·연락처는 첨부하지 않고, 사용자가 메일 앱에서 내용을 확인해 보낸다.
Future<void> composeChatReport(
  BuildContext context, {
  required ChatRoom room,
  required bool Function() isCurrentRoom,
  Future<bool> Function(String, {String? subject, String? body}) openMail =
      openMailTo,
}) async {
  final reason = await showAppBottomSheet<_ReportReason>(
    context,
    scrollable: true,
    backgroundColor: context.colors.fillNormal,
    builder: (_) => const _ReportSheet(),
  );
  if (reason == null || !context.mounted || !isCurrentRoom()) return;
  final type = room.kind == ChatRoomKind.inquiry ? '문의 채팅' : '공연 채팅';
  const subject = '하이파이브 채팅 신고';
  final body = '채팅 종류: $type\n채팅방 번호: ${room.id}\n신고 사유: ${reason.label}';
  final opened = await openMail(
    supportEmailAddress,
    subject: subject,
    body: body,
  );
  if (opened || !context.mounted || !isCurrentRoom()) return;

  final copy = await showAppDialog(
    context,
    title: '메일 앱을 열 수 없어요',
    message: '받는 주소와 신고 내용을 복사해 사용하시는 메일에서 보내 주세요.\n$supportEmailAddress',
    cancelLabel: '닫기',
    confirmLabel: '메일 내용 복사',
  );
  if (!copy || !context.mounted || !isCurrentRoom()) return;
  try {
    await Clipboard.setData(
      ClipboardData(text: '받는 사람: $supportEmailAddress\n제목: $subject\n\n$body'),
    );
    if (context.mounted && isCurrentRoom()) {
      showAppToast(context, '받는 주소와 신고 내용을 복사했어요.');
    }
  } on PlatformException {
    if (context.mounted && isCurrentRoom()) {
      showAppToast(context, '메일 내용을 복사하지 못했어요. $supportEmailAddress');
    }
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  _ReportReason? _reason;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x4,
    children: [
      const AppModalHeader(
        title: '신고 사유를 선택해 주세요',
        subtitle: '선택한 사유와 채팅방 번호로 메일을 작성해요. 메일 앱에서 직접 보내 주세요.',
      ),
      for (final reason in _ReportReason.values)
        ReportItem(
          key: ValueKey('chat_report_reason_${reason.name}'),
          label: reason.label,
          selected: _reason == reason,
          onTap: () => setState(() => _reason = reason),
        ),
      AppButton(
        key: const ValueKey('chat_report_compose'),
        label: '운영팀에 메일 작성',
        onPressed: _reason == null
            ? null
            : () => Navigator.pop(context, _reason),
      ),
      AppButton(
        key: const ValueKey('chat_report_close'),
        label: '닫기',
        variant: AppButtonVariant.weak,
        onRaisedSurface: true,
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}
