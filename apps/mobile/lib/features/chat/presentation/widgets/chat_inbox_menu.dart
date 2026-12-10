import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';

enum ChatInboxAction { notifications, edit }

Future<ChatInboxAction?> showChatInboxMenu(
  BuildContext context, {
  required bool canEdit,
}) => showAppBottomSheet<ChatInboxAction>(
  context,
  scrollable: true,
  backgroundColor: context.colors.fillNormal,
  builder: (sheet) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x2,
    children: [
      AppListRow(
        key: const ValueKey('chat_inbox_settings'),
        title: '앱 안 알림 설정',
        leading: const AppIcon(AppIcons.bell),
        enabled: canEdit,
        onTap: () => Navigator.pop(sheet, ChatInboxAction.notifications),
      ),
      AppListRow(
        key: const ValueKey('chat_inbox_edit'),
        title: '채팅 편집',
        leading: const AppIcon(AppIcons.checkDouble),
        enabled: canEdit,
        onTap: () => Navigator.pop(sheet, ChatInboxAction.edit),
      ),
      AppButton(
        label: '닫기',
        variant: AppButtonVariant.weak,
        onRaisedSurface: true,
        onPressed: () => Navigator.pop(sheet),
      ),
    ],
  ),
);
