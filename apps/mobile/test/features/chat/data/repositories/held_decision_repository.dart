import 'dart:async';

import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_report_reason.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

/// 실제 fake의 결과 전달만 보류한다. 권한·저장·결정 로직은 delegate가 실행한다.
class HeldDecisionRepository implements ChatRepository {
  HeldDecisionRepository(this.delegate, {this.holdMembership = false});
  final FakeChatRepository delegate;
  final bool holdMembership;
  final gate = Completer<void>();
  final membershipGate = Completer<void>();

  @override
  int get roleRevision => delegate.roleRevision;
  @override
  void markRead(String roomId, String throughMessageId) =>
      delegate.markRead(roomId, throughMessageId);
  @override
  Future<String> createInquiry({
    required String recruitPostId,
    required String bandId,
  }) => delegate.createInquiry(recruitPostId: recruitPostId, bandId: bandId);
  @override
  Stream<List<ChatRoomSummary>> inbox({ChatInboxTab tab = ChatInboxTab.all}) =>
      delegate.inbox(tab: tab);
  @override
  Future<void> leaveRoom(String roomId) => delegate.leaveRoom(roomId);
  @override
  Stream<ChatRoom> watchRoom(String roomId) => delegate.watchRoom(roomId);
  @override
  Future<void> loadOlder(String roomId) => delegate.loadOlder(roomId);
  @override
  Future<void> send(String roomId, String text, {String? bandId}) =>
      delegate.send(roomId, text, bandId: bandId);
  @override
  Future<ChatRoom> decideInquiry(
    String roomId,
    InquiryDecision decision,
  ) async {
    await gate.future;
    return delegate.decideInquiry(roomId, decision);
  }

  @override
  Future<ConcertMembershipGrant?> membershipGrant(String roomId) async {
    final grant = await delegate.membershipGrant(roomId);
    if (holdMembership) await membershipGate.future;
    return grant;
  }

  @override
  Future<void> report(
    String roomId,
    ChatReportReason reason, {
    String? detail,
  }) => delegate.report(roomId, reason, detail: detail);

  @override
  Future<void> block(String roomId) => delegate.block(roomId);

  @override
  Future<void> setMuted(String roomId, bool muted) =>
      delegate.setMuted(roomId, muted);

  @override
  void dispose() => delegate.dispose();
}
