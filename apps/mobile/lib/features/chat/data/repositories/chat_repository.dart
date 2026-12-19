import '../../models/chat_inbox_item.dart';
import '../../models/chat_report_reason.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';
import '../../models/inquiry_decision.dart';

/// 합동공연 페이지에서 서버가 발급한 공연 채팅방을 찾는다.
abstract interface class ConcertChatLookup {
  Future<String> findConcertRoom(int concertId);
}

/// 서버 알림을 받거나 앱에 복귀했을 때 열려 있는 대화만 보충한다.
abstract interface class ChatActivityRefresh {
  void refreshOpenChats({int? roomId});
}

/// 한 로그인 수명에 묶인 핸들. 서버 계약은 docs/api/chat.md.
/// 권한은 서버가 방마다 알려 준 값([ChatRoom.access]·[ChatRoom.viewer])만 쓰고,
/// 인증 토큰에서 역할을 추론하지 않는다.
abstract interface class ChatRepository {
  /// 이 핸들의 권한 임기. 폐기된 핸들이면 [ChatFailure.sessionEnded]를 던진다.
  /// 화면에 보인 권한으로 시작한 명령이 대표자 변경 후 실행되는 것을 막는다.
  int get roleRevision;

  /// 공고에 문의한다. [bandId]는 내가 대표자인 밴드.
  /// 새 방이든 이미 문의한 공고의 기존 방이든 이동할 방 id를 돌려준다.
  Future<String> createInquiry({
    required String recruitPostId,
    required String bandId,
  });

  /// 메시지함. 구독을 새로 시작할 때마다 다시 조회한다.
  Stream<List<ChatRoomSummary>> inbox({ChatInboxTab tab = ChatInboxTab.all});

  /// 내 메시지함에서만 숨긴다. 새 메시지가 오거나 다시 문의하면 다시 보인다.
  Future<void> leaveRoom(String roomId);

  /// 방에 들어간다. 구독하는 동안만 새 메시지를 실시간으로 받는다.
  Stream<ChatRoom> watchRoom(String roomId);

  /// [ChatRoom.hasOlder]인 방의 더 오래된 메시지를 불러 [watchRoom]에 반영한다.
  Future<void> loadOlder(String roomId);

  /// 보낸 팀은 서버가 정한다 (두 팀 모두의 대표자면 두 팀). 앱은 밴드를 고르지 않는다.
  Future<void> send(String roomId, String text);

  /// 명세 없음: 현재 로그인 세션에서 실제 표시한 메시지까지 읽는다.
  /// 더 오래된 스냅샷은 이미 기록한 읽음 위치를 되돌리지 않는다.
  void markRead(String roomId, String throughMessageId);
  Future<ChatRoom> decideInquiry(String roomId, InquiryDecision decision);

  /// 수락된 방의 공연+밴드 합류 정보. 수락 전이면 null.
  Future<ConcertMembershipGrant?> membershipGrant(String roomId);

  /// 방을 신고한다. [reason]이 기타면 [detail]이 필요하다.
  /// 신고 시점의 최근 메시지는 서버가 운영자에게 함께 보낸다.
  Future<void> report(String roomId, ChatReportReason reason, {String? detail});

  /// 문의방의 상대 대표자를 차단한다. 성공하면 이 방은 내 메시지함에서 사라진다.
  Future<void> block(String roomId);

  /// 이 방의 새 메시지 알림을 끄거나 켠다. 서버에 사람마다 저장되고, 방과 메시지함의 [ChatRoom.muted]에 반영된다.
  Future<void> setMuted(String roomId, bool muted);

  /// 로그아웃·계정 전환 시 캐시·소켓과 함께 폐기한다.
  /// 보관된 이전 핸들의 읽기·쓰기·구독도 반드시 거부한다.
  void dispose();
}
