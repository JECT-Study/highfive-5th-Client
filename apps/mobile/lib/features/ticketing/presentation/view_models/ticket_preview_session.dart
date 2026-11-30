import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/ticket_account_owner.dart';
import '../../models/ticket_application_page.dart';
import '../../models/ticket_role.dart';
import '../../models/ticket_schedule.dart';
import '../../models/ticket_sales_status.dart';
import '../../models/ticket_settings.dart';
import '../../data/repositories/local_ticket_account_owner_repository.dart';
import '../../data/repositories/ticket_page_repository.dart';
import '../../data/repositories/ticket_sales_repository.dart';
import '../../data/repositories/ticket_settings_repository.dart';
import '../../data/repositories/fixture_ticket_roster_repository.dart';
import '../../data/repositories/ticket_roster_access.dart';

class TicketPreviewAccessDenied implements Exception {
  const TicketPreviewAccessDenied();
}

/// 명세 없음: dev 경로 한 번의 방문 동안만 존재하는 합성 공연 세션.
/// 공연 데이터는 유지하고 행위자만 교체한다. 인증 계정과 연결하지 않는다.
class TicketPreviewSession extends ChangeNotifier
    implements ValueListenable<TicketPageScope> {
  TicketPreviewSession(
    this._pageRepository,
    this._settingsStore,
    this._ownerData,
    this._salesData,
    this._rosterData, {
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final TicketPageRepository _pageRepository;
  final TicketSettingsStore _settingsStore;
  final DateTime Function() now;
  String _actorId = 'demo-guest';
  bool _active = true;
  Object _visitToken = Object();
  bool Function()? _routeActive;

  void bindRoute(bool Function() isActive) => _routeActive = isActive;
  int _generation = 0;

  final LocalTicketAccountOwnerRepository _ownerData;
  final TicketSalesRepository _salesData;
  final FixtureTicketRosterRepository _rosterData;
  TicketRosterAccess? _roster;
  _SessionAccountOwners? _accountOwners;
  _SessionPages? _pages;
  _SessionSales? _sales;
  TicketSettingsRepository? _settings;

  LocalTicketAccountOwnerRepository get accountOwners =>
      _accountOwners ??= _SessionAccountOwners(this);
  TicketPageRepository get pages => _pages ??= _SessionPages(this);
  TicketSalesRepository get sales => _sales ??= _SessionSales(this);
  TicketRosterAccess get roster {
    if (!_active) throw const TicketPreviewAccessDenied();
    _rosterData.useSchedule(_settingsStore);
    final generation = _generation;
    final currentScope = scope;
    _rosterData.useVisit(
      _visitToken,
      currentScope,
      () =>
          _generation == generation &&
          isCurrent(currentScope) &&
          (_routeActive?.call() ?? false),
    );
    final previous = _roster;
    if (previous != null && !previous.isValid) {
      unawaited(previous.dispose());
      _roster = null;
    }
    return _roster ??= TicketRosterAccess(
      _rosterData,
      scope: currentScope,
      isVisitCurrent: () => _routeActive?.call() ?? false,
      isCurrent: () => _generation == generation && isCurrent(currentScope),
    );
  }

  TicketSettingsRepository get settings {
    if (!_active) throw const TicketPreviewAccessDenied();
    return _settings ??= TicketSettingsRepository(
      role: TicketRole.organizer,
      concert: TicketSettingsConcert.demo,
      actorId: ticketPreviewActorId,
      now: now,
      store: _settingsStore,
      currentScope: () => pageScope,
    );
  }

  String get actorId => _actorId;
  List<TicketOwnerMember> get actorChoices =>
      LocalTicketAccountOwnerRepository.members;
  int get generation => _generation;
  TicketOwnerScope get scope =>
      (concertId: ticketPreviewConcertId, actorId: _actorId);
  TicketAccountActor get actor =>
      _ownerData.resolveActor(scope.concertId, scope.actorId);
  TicketPageScope get pageScope =>
      (concertId: scope.concertId, actorId: scope.actorId, role: actor.role);

  @override
  TicketPageScope get value => pageScope;

  /// 고정 선택지 외 ID/역할 입력을 받지 않는다.
  void selectActor(String id) {
    if (!_active || !ticketPreviewRoles.containsKey(id)) {
      throw const TicketPreviewAccessDenied();
    }
    if (_actorId == id) return;
    _rosterData.endVisit(_visitToken);
    _visitToken = Object();
    _settings?.close();
    final roster = _roster;
    if (roster != null) unawaited(roster.dispose());
    _roster = null;
    _settings = null;
    _accountOwners = null;
    _pages = null;
    _sales = null;
    _actorId = id;
    _generation++;
    notifyListeners();
  }

  bool isCurrent(TicketOwnerScope requested) =>
      _active && (_routeActive?.call() ?? true) && requested == scope;

  bool allows(TicketPageScope requested, {bool organizer = false}) =>
      isCurrent((concertId: requested.concertId, actorId: requested.actorId)) &&
      requested.role == actor.role &&
      actor.role != TicketRole.outsider &&
      (!organizer || actor.canManageAccountOwner);

  /// 후속 온라인 입금 명령은 실행 직전에 호출한다. 캐시된 capability를 받지 않는다.
  TicketAccountActor requireOnlineDepositActor(TicketOwnerScope requested) {
    if (!isCurrent(requested)) throw const TicketPreviewAccessDenied();
    final resolved = actor;
    if (!resolved.canConfirmOnlineDeposit) {
      throw const TicketPreviewAccessDenied();
    }
    return resolved;
  }

  /// 페이지 생성 경계에서도 확인하므로 생성된 페이지에는 항상 판매 시계가 있다.
  TicketSchedule get operationalSchedule =>
      settings.readSchedule() ??
      (throw const TicketPageFailure(TicketPageFailureReason.unavailable));

  /// 재개 시 현재 방문이 공유하는 공연 저장소의 종료를 즉시 재판정한다.
  void refreshLifetime() => _rosterData.refreshLifetime();

  /// 성공한 경로 pop은 퇴장 애니메이션보다 먼저 방문 권한을 폐기한다.
  void closeVisit() {
    if (!_invalidateVisit()) return;
    // 열린 화면의 통지와 provider 자체의 폐기를 구분한다.
    notifyListeners();
  }

  bool _invalidateVisit() {
    if (!_active) return false;
    _active = false;
    _rosterData.endVisit(_visitToken);
    _actorId = 'demo-guest';
    final roster = _roster;
    _roster = null;
    if (roster != null) unawaited(roster.dispose());
    _settings?.close();
    return true;
  }

  @override
  void dispose() {
    _invalidateVisit();
    super.dispose();
  }
}

class _SessionPages implements TicketPageRepository {
  _SessionPages(this.session) : generation = session.generation;

  final TicketPreviewSession session;
  final int generation;
  TicketPageRepository get _delegate => session._pageRepository;

  void _require(TicketPageScope scope, {bool creating = false}) {
    if (session.generation != generation ||
        !session.allows(scope, organizer: creating)) {
      throw const TicketPageFailure(TicketPageFailureReason.forbidden);
    }
  }

  @override
  Future<TicketApplicationPage?> find(TicketPageScope scope) async {
    _require(scope);
    final page = await _delegate.find(scope);
    _require(scope);
    return page;
  }

  @override
  Future<TicketApplicationPage> create(TicketPageScope scope) async {
    _require(scope, creating: true);
    session.operationalSchedule;
    final page = await _delegate.create(scope);
    _require(scope, creating: true);
    return page;
  }

  @override
  Stream<TicketApplicationPage> watch(TicketPageScope scope) {
    _require(scope);
    return _delegate
        .watch(scope)
        .where(
          (_) => session.generation == generation && session.allows(scope),
        );
  }
}

class _SessionSales extends TicketSalesRepository {
  _SessionSales(this.session)
    : generation = session.generation,
      super(now: session.now);

  final TicketPreviewSession session;
  final int generation;

  void _require(TicketPageScope scope) {
    if (session.generation != generation ||
        !session.allows(scope, organizer: true)) {
      throw const TicketPreviewAccessDenied();
    }
  }

  @override
  TicketSalesStatus read(TicketPageScope scope, TicketSchedule schedule) {
    _require(scope);
    // 인자로 보관한 예전 시계도 신뢰하지 않고 세션의 저장 일정으로 읽는다.
    return session._salesData.read(scope, session.operationalSchedule);
  }

  @override
  TicketSalesStatus change(
    TicketPageScope scope,
    TicketSchedule schedule,
    TicketSalesAction action,
  ) {
    _require(scope);
    return session._salesData.change(
      scope,
      session.operationalSchedule,
      action,
    );
  }
}

class _SessionAccountOwners extends LocalTicketAccountOwnerRepository {
  _SessionAccountOwners(this.session) : generation = session.generation;

  final TicketPreviewSession session;
  final int generation;

  @override
  Stream<String> get changes {
    return session._ownerData.changes.where(
      (_) => session._active && session.generation == generation,
    );
  }

  void _requireCurrent(TicketOwnerScope scope) {
    if (session.generation != generation || !session.isCurrent(scope)) {
      throw const TicketAccountOwnerException(
        TicketAccountOwnerFailure.forbidden,
      );
    }
  }

  @override
  TicketAccountActor resolveActor(String concertId, String actorId) {
    _requireCurrent((concertId: concertId, actorId: actorId));
    return session._ownerData.resolveActor(concertId, actorId);
  }

  @override
  TicketAccountOwnerSnapshot read(TicketOwnerScope scope) {
    _requireCurrent(scope);
    return session._ownerData.read(scope);
  }

  @override
  TicketAccountOwnerSnapshot assign(TicketOwnerScope scope, String memberId) {
    _requireCurrent(scope);
    return session._ownerData.assign(scope, memberId);
  }

  @override
  TicketAccountOwnerSnapshot revoke(TicketOwnerScope scope) {
    _requireCurrent(scope);
    return session._ownerData.revoke(scope);
  }
}
