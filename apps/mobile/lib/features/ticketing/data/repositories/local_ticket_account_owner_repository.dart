import 'dart:async';

import '../../models/ticket_account_owner.dart';
import '../../models/ticket_role.dart';

/// 메모리 전용 합성 프리뷰. 계좌 데이터·통신·영속 저장은 없다.
class LocalTicketAccountOwnerRepository {
  // 명세 없음: canonical 합성 공연의 고정 참여자만 사용한다.
  static const members = [
    TicketOwnerMember('demo-host', '샘플 대표', [TicketOwnerTeam.a]),
    TicketOwnerMember('demo-member-a', '샘플 멤버 A', [
      TicketOwnerTeam.a,
      TicketOwnerTeam.b,
    ]),
    TicketOwnerMember('demo-member-b', '샘플 멤버 B', [TicketOwnerTeam.b]),
  ];

  final _owners = <String, String>{};
  final _changes = StreamController<String>.broadcast(sync: true);

  /// 지정·교체·해제 후 해당 공연 ID를 발행한다.
  Stream<String> get changes => _changes.stream;

  bool _knownConcert(String id) => id == ticketPreviewConcertId;

  TicketOwnerMember? _member(String id) {
    for (final member in members) {
      if (member.id == id) return member;
    }
    return null;
  }

  /// 후속 입금 명령은 실행할 때마다 이 메서드로 최신 권한을 판단한다.
  /// UI에 저장해 둔 actor/role을 명령의 권한 증명으로 받지 않는다.
  TicketAccountActor resolveActor(String concertId, String actorId) {
    final participating =
        !_changes.isClosed &&
        _knownConcert(concertId) &&
        _member(actorId) != null;
    return TicketAccountActor(
      concertId: concertId,
      actorId: actorId,
      role: participating
          ? ticketPreviewRoles[actorId] ?? TicketRole.outsider
          : TicketRole.outsider,
      isAccountOwner: participating && _owners[concertId] == actorId,
    );
  }

  TicketAccountOwnerSnapshot read(TicketOwnerScope scope) {
    final actor = resolveActor(scope.concertId, scope.actorId);
    // 외부인은 현재 주인과 참여자 목록도 볼 수 없다.
    if (actor.role == TicketRole.outsider) {
      return TicketAccountOwnerSnapshot(actor: actor, members: const []);
    }
    return TicketAccountOwnerSnapshot(
      actor: actor,
      members: members,
      owner: _member(_owners[scope.concertId] ?? ''),
    );
  }

  /// 한 슬롯을 덮어써 교체한다. 복수 주인이 존재하는 중간 상태가 없다.
  TicketAccountOwnerSnapshot assign(TicketOwnerScope scope, String memberId) {
    _requireOrganizer(scope);
    if (_member(memberId) == null) {
      throw const TicketAccountOwnerException(
        TicketAccountOwnerFailure.unknownMember,
      );
    }
    if (_owners[scope.concertId] != memberId) {
      _owners[scope.concertId] = memberId;
      _changes.add(scope.concertId);
    }
    return read(scope);
  }

  TicketAccountOwnerSnapshot revoke(TicketOwnerScope scope) {
    _requireOrganizer(scope);
    if (_owners.remove(scope.concertId) != null) {
      _changes.add(scope.concertId);
    }
    return read(scope);
  }

  void _requireOrganizer(TicketOwnerScope scope) {
    if (!_knownConcert(scope.concertId)) {
      throw const TicketAccountOwnerException(
        TicketAccountOwnerFailure.unknownConcert,
      );
    }
    if (!resolveActor(scope.concertId, scope.actorId).canManageAccountOwner) {
      throw const TicketAccountOwnerException(
        TicketAccountOwnerFailure.forbidden,
      );
    }
  }

  Future<void> dispose() {
    _owners.clear();
    return _changes.close();
  }
}
