import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../models/chat_room.dart';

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
    final reason = error is ChatException
        ? (error as ChatException).reason
        : null;
    final message = switch (reason) {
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
      null => fallbackMessage,
    };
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
