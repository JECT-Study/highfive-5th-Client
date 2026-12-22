import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../models/chat_room.dart';

/// 날짜가 바뀐 첫 메시지 위에 두는 날짜 (예: 2026년 12월 22일 화요일). 기기 시간대로 나눈다.
class ChatDateSeparator extends StatelessWidget {
  const ChatDateSeparator({super.key, required this.sentAt});

  final DateTime sentAt;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  /// [messages]의 [index]번째 메시지가 그날의 첫 메시지인지. 메시지는 오래된 순서다.
  static bool startsDay(List<ChatMessage> messages, int index) =>
      index == 0 ||
      !DateUtils.isSameDay(
        messages[index - 1].sentAt.toLocal(),
        messages[index].sentAt.toLocal(),
      );

  @override
  Widget build(BuildContext context) {
    final date = sentAt.toLocal();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.x5),
      child: Text(
        '${date.year}년 ${date.month}월 ${date.day}일 '
        '${_weekdays[date.weekday - 1]}요일',
        textAlign: TextAlign.center,
        style: context.textStyles.caption1Medium.copyWith(
          color: context.colors.labelSupporting,
        ),
      ),
    );
  }
}
