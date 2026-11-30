import 'dart:async';

import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

/// 실제 fake의 결과 전달만 보류한다. 권한·저장·결정 로직은 delegate가 실행한다.
class HeldDecisionRepository implements ChatRepository {
  HeldDecisionRepository(this.delegate, {this.holdMembership = false});
  final ChatRepository delegate;
  final bool holdMembership;
  final gate = Completer<void>();
  final membershipGate = Completer<void>();

  @override
  ChatActor get actor => delegate.actor;
  @override
  void markRead(String roomId, String throughMessageId) =>
      delegate.markRead(roomId, throughMessageId);
  @override
  Future<ChatRoom> openInquiry(InquiryTarget target) =>
      delegate.openInquiry(target);
  @override
  Stream<List<ChatRoom>> rooms() => delegate.rooms();
  @override
  Stream<ChatRoom> watchRoom(String roomId) => delegate.watchRoom(roomId);
  @override
  Future<void> send(String roomId, String text) => delegate.send(roomId, text);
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
  void dispose() => delegate.dispose();
}
