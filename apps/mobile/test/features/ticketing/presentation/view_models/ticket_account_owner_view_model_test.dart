import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_account_owner.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_account_owner_view_model.dart';

const _host = (concertId: ticketPreviewConcertId, actorId: 'demo-host');
const _member = (concertId: ticketPreviewConcertId, actorId: 'demo-member-a');

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer();
    container.listen(ticketAccountOwnerProvider(_host), (_, _) {});
  });
  tearDown(() => container.dispose());

  test('선택 후 지정하면 저장된 담당자를 표시하고 임시 선택을 비운다', () {
    final vm = container.read(ticketAccountOwnerProvider(_host).notifier);
    expect(
      container.read(ticketAccountOwnerProvider(_host)).canAssign,
      isFalse,
    );
    vm.select('demo-member-a');
    expect(container.read(ticketAccountOwnerProvider(_host)).canAssign, isTrue);

    vm.assign();

    final state = container.read(ticketAccountOwnerProvider(_host));
    expect(state.snapshot.owner?.id, 'demo-member-a');
    expect(state.selectedId, isNull);
    expect(state.canAssign, isFalse);
  });

  test('다른 화면의 지정 교체 해제가 구독 중인 행위자 권한에 즉시 반영된다', () {
    final observed = <bool>[];
    container.listen(
      ticketAccountActorProvider(_member),
      (_, actor) => observed.add(actor.canConfirmOnlineDeposit),
      fireImmediately: true,
    );
    final repository = container.read(ticketAccountOwnerRepositoryProvider);

    repository.assign(_host, 'demo-member-a');
    expect(
      container.read(ticketAccountActorProvider(_member)).isAccountOwner,
      isTrue,
    );
    repository.assign(_host, 'demo-member-b');
    expect(
      container.read(ticketAccountActorProvider(_member)).isAccountOwner,
      isFalse,
    );
    repository.assign(_host, 'demo-member-a');
    expect(
      container.read(ticketAccountActorProvider(_member)).isAccountOwner,
      isTrue,
    );
    repository.revoke(_host);

    expect(
      container.read(ticketAccountActorProvider(_member)).isAccountOwner,
      isFalse,
    );
    expect(observed, [false, true, false, true, false]);
  });

  test('팀을 바꿔도 같은 멤버의 선택과 단일 담당자 권한을 유지한다', () {
    final vm = container.read(ticketAccountOwnerProvider(_host).notifier);
    vm.select('demo-member-a');

    vm.selectTeam(TicketOwnerTeam.b);

    var state = container.read(ticketAccountOwnerProvider(_host));
    expect(state.selectedId, 'demo-member-a');
    expect(state.visibleMembers.map((member) => member.id), [
      'demo-member-a',
      'demo-member-b',
    ]);
    expect(state.canAssign, isTrue);
    vm.assign();
    vm.selectTeam(TicketOwnerTeam.a);
    state = container.read(ticketAccountOwnerProvider(_host));
    expect(state.snapshot.owner?.id, 'demo-member-a');
    expect(state.selectedId, isNull);
    expect(
      container
          .read(ticketAccountOwnerRepositoryProvider)
          .resolveActor(ticketPreviewConcertId, 'demo-member-a')
          .isAccountOwner,
      isTrue,
    );
  });

  test('행위자와 공연을 전환하면 이전 화면의 선택과 권한을 가져오지 않는다', () {
    final vm = container.read(ticketAccountOwnerProvider(_host).notifier);
    vm.selectTeam(TicketOwnerTeam.b);
    vm.select('demo-member-b');
    expect(
      container.read(ticketAccountOwnerProvider(_host)).selectedId,
      'demo-member-b',
    );
    expect(container.read(ticketAccountOwnerProvider(_host)).canAssign, isTrue);
    const other = (concertId: 'demo-concert-other', actorId: 'demo-host');
    container.listen(ticketAccountOwnerProvider(other), (_, _) {});
    container.listen(ticketAccountOwnerProvider(_member), (_, _) {});

    final otherState = container.read(ticketAccountOwnerProvider(other));
    final memberState = container.read(ticketAccountOwnerProvider(_member));

    expect(otherState.selectedId, isNull);
    expect(otherState.snapshot.owner, isNull);
    expect(otherState.snapshot.actor.canManageAccountOwner, isFalse);
    expect(memberState.selectedId, isNull);
    expect(memberState.snapshot.actor.canManageAccountOwner, isFalse);
    expect(memberState.canAssign, isFalse);
  });

  test('다른 팀만 속한 선택은 필터를 바꾸면 비우고 지정할 수 없다', () {
    final vm = container.read(ticketAccountOwnerProvider(_host).notifier);
    vm.selectTeam(TicketOwnerTeam.b);
    vm.select('demo-member-b');

    vm.selectTeam(TicketOwnerTeam.a);

    final state = container.read(ticketAccountOwnerProvider(_host));
    expect(state.selectedId, isNull);
    expect(state.canAssign, isFalse);
    vm.assign();
    expect(
      container.read(ticketAccountOwnerProvider(_host)).snapshot.owner,
      isNull,
    );
  });

  test('이전 팀 콜백으로 숨은 멤버를 다시 선택하거나 지정할 수 없다', () {
    final vm = container.read(ticketAccountOwnerProvider(_host).notifier);
    vm.selectTeam(TicketOwnerTeam.b);
    void oldCallback() => vm.select('demo-member-b');
    oldCallback();
    vm.selectTeam(TicketOwnerTeam.a);

    oldCallback();

    final state = container.read(ticketAccountOwnerProvider(_host));
    expect(state.selectedId, isNull);
    expect(state.canAssign, isFalse);
    expect(state.failure, TicketAccountOwnerFailure.unknownMember);
    vm.assign();
    expect(
      container.read(ticketAccountOwnerProvider(_host)).snapshot.owner,
      isNull,
    );
  });

  test('권한 없는 해제는 실패 상태가 되고 기존 담당자는 유지된다', () {
    container
        .read(ticketAccountOwnerRepositoryProvider)
        .assign(_host, 'demo-member-a');
    container.listen(ticketAccountOwnerProvider(_member), (_, _) {});
    final vm = container.read(ticketAccountOwnerProvider(_member).notifier);

    vm.revoke();

    final state = container.read(ticketAccountOwnerProvider(_member));
    expect(state.failure, TicketAccountOwnerFailure.forbidden);
    expect(state.snapshot.owner?.id, 'demo-member-a');
  });

  test('잘못된 선택은 오류로 표시하고 유효한 선택으로 복구한다', () {
    final vm = container.read(ticketAccountOwnerProvider(_host).notifier);
    vm.select('unknown-fixture');
    expect(
      container.read(ticketAccountOwnerProvider(_host)).failure,
      TicketAccountOwnerFailure.unknownMember,
    );

    vm.select('demo-member-a');
    vm.assign();

    final state = container.read(ticketAccountOwnerProvider(_host));
    expect(state.failure, isNull);
    expect(state.snapshot.owner?.id, 'demo-member-a');
  });
}
