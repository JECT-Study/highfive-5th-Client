import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../models/chat_room.dart';

/// 채팅 오류를 사용자 안내 문구로 바꾼다. 채팅 오류가 아니면 [fallback]을 쓴다.
String chatFailureMessage(
  Object? error, {
  String fallback = '채팅을 불러오지 못했어요. 다시 시도해 주세요.',
}) {
  final reason = error is ChatException ? error.reason : null;
  return switch (reason) {
    ChatFailure.unavailable => '문의 채팅을 준비하고 있어요. 나중에 다시 확인해 주세요.',
    ChatFailure.sessionEnded => '채팅 세션이 종료됐어요. 메시지함에서 다시 열어 주세요.',
    ChatFailure.forbidden => '이 대화에 참여할 권한이 없어요. 메시지함을 확인해 주세요.',
    ChatFailure.roomMissing => '채팅방을 찾지 못했어요. 메시지함에서 다시 열어 주세요.',
    ChatFailure.emptyMessage => '메시지를 입력한 뒤 다시 보내 주세요.',
    ChatFailure.decisionConflict => '이미 처리된 문의예요. 현재 결과를 확인해 주세요.',
    ChatFailure.offline => '인터넷 연결을 확인한 뒤 다시 시도해 주세요.',
    ChatFailure.invalidInput => '입력한 내용을 확인한 뒤 다시 시도해 주세요.',
    ChatFailure.messageTooLong => '메시지는 1,000자까지 보낼 수 있어요. 내용을 확인해 주세요.',
    ChatFailure.senderBandRequired => '메시지를 보낼 밴드를 선택해 주세요.',
    ChatFailure.counterpartLeft => '상대가 채팅방을 나갔어요.',
    ChatFailure.postMissing => '공고를 찾지 못했어요. 삭제된 공고일 수 있어요.',
    ChatFailure.ownBand => '내가 속한 밴드에는 문의할 수 없어요.',
    ChatFailure.bandMissing => '문의할 밴드를 찾지 못했어요. 밴드 목록을 확인해 주세요.',
    ChatFailure.ownPost => '우리 밴드의 공고에는 문의할 수 없어요.',
    ChatFailure.postClosed => '마감되었거나 문의할 수 없는 공고예요.',
    ChatFailure.inquiryBusy => '문의가 동시에 접수됐어요. 잠시 후 다시 시도해 주세요.',
    ChatFailure.invalidReadPosition => '현재 대화에서 읽은 위치를 확인할 수 없어요.',
    ChatFailure.notAnswerable => '참가 수락이나 거절은 공고 문의방에서만 할 수 있어요.',
    ChatFailure.concertNotEnded => '공연이 끝난 뒤에 채팅방에서 나갈 수 있어요.',
    ChatFailure.concertMissing => '공연이 삭제되어 수락할 수 없어요.',
    ChatFailure.forbiddenWord => '사용할 수 없는 단어가 포함돼 있어요',
    ChatFailure.blockedByMe => '차단한 상대에게는 문의할 수 없어요',
    ChatFailure.blockedByCounterpart => '지금은 이 밴드와 문의를 주고받을 수 없어요.',
    ChatFailure.notBlockable => '이 채팅방에서는 차단할 수 없어요.',
    ChatFailure.reportDetailRequired => '기타 사유의 내용을 입력해 주세요.',
    null => fallback,
  };
}

class ChatStatus extends StatelessWidget {
  const ChatStatus({
    super.key,
    required this.error,
    this.onRetry,
    this.fallbackMessage = '채팅을 불러오지 못했어요. 다시 시도해 주세요.',
  });
  final Object error;
  final VoidCallback? onRetry;
  final String fallbackMessage;

  @override
  Widget build(BuildContext context) {
    final message = chatFailureMessage(error, fallback: fallbackMessage);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(liveRegion: true, child: Text(message)),
          if (onRetry != null) AppButton(label: '다시 시도', onPressed: onRetry),
        ],
      ),
    );
  }
}

/// 사용할 수 없는 단어로 전송이 거절됐을 때 입력창 바로 위에 두는 안내 (Figma 2640:33091).
/// 글을 고칠 때까지 보이고, 입력창은 [MessageInputBar.invalid]로 함께 표시한다.
class ChatForbiddenWordNotice extends StatelessWidget {
  const ChatForbiddenWordNotice({super.key});

  @override
  Widget build(BuildContext context) => AppNotice(
    message: chatFailureMessage(const ChatException(ChatFailure.forbiddenWord)),
    icon: AppIcon(
      AppIcons.exclamation,
      color: context.colors.statusDestructive,
    ),
  );
}
