import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/ticket_role.dart';
import '../providers/ticket_account_owner_providers.dart';
import '../providers/ticket_preview_actor_overrides.dart';
import '../providers/ticket_preview_session_provider.dart';
import '../providers/ticket_roster_providers.dart';
import '../providers/ticket_deposit_providers.dart';
import '../providers/ticket_reversal_providers.dart';
import '../view_models/ticket_deposit_view_model.dart';
import '../view_models/ticket_reversal_view_model.dart';
import '../view_models/ticket_roster_view_model.dart';
import '../widgets/ticket_sales_section.dart';
import '../widgets/ticket_sharing_entry.dart';
import 'ticket_account_owner_view.dart';
import 'ticket_page_view.dart';
import 'ticket_preview_workspace.dart';
import 'ticket_roster_section.dart';

/// 명세 없음: 앱의 명시적 dev 경로에서만 마운트하는 합성 역할 미리보기.
/// Layout: 고정 행위자 선택 + 역할별 Navigator. 각 경로의 본문만 세로 스크롤.
/// 우선순위: 합성 행위자 → 현재 권한 → 그 권한의 티켓 기능.
class TicketManagementPreview extends StatelessWidget {
  const TicketManagementPreview({super.key});

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      ticketPreviewSessionProvider.overrideWith(createTicketPreviewSession),
    ],
    child: const _TicketManagementVisit(),
  );
}

class _TicketManagementVisit extends ConsumerStatefulWidget {
  const _TicketManagementVisit();

  @override
  ConsumerState<_TicketManagementVisit> createState() =>
      _TicketManagementVisitState();
}

class _TicketManagementVisitState extends ConsumerState<_TicketManagementVisit>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      ref.read(ticketPreviewSessionProvider).bindRoute(() => route.isActive);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(ticketPreviewSessionProvider).refreshLifetime();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    final session = ref.watch(ticketPreviewSessionProvider);
    return PopScope<Object?>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) session.closeVisit();
      },
      child: ValueListenableBuilder(
        valueListenable: session,
        builder: (context, scope, child) {
          if (!session.isCurrent((
            concertId: scope.concertId,
            actorId: scope.actorId,
          ))) {
            return const SizedBox.shrink();
          }
          final generation = session.generation;
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.x4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.x2,
                      children: [
                        Text(
                          '합성 행위자 선택 · 로컬 미리보기',
                          style: context.textStyles.caption1Regular,
                        ),
                        Wrap(
                          spacing: AppSpacing.x2,
                          runSpacing: AppSpacing.x2,
                          children: [
                            for (final member in session.actorChoices)
                              AppChip(
                                key: ValueKey('ticketActor_${member.id}'),
                                label: member.label,
                                selected: session.actorId == member.id,
                                onTap: () => session.selectActor(member.id),
                              ),
                            AppChip(
                              key: const ValueKey('ticketActor_demo-guest'),
                              label: '샘플 외부인',
                              selected: session.actorId == 'demo-guest',
                              onTap: () => session.selectActor('demo-guest'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ProviderScope(
                      // 행위자 화면·검색·진행 중 VM을 버리고 저장소만 계속 보관한다.
                      key: ValueKey((session, session.generation)),
                      overrides: [
                        ...ticketPreviewActorOverrides(session),
                        ticketRosterActorScopeProvider.overrideWithValue(
                          session,
                        ),
                        ticketRosterRepositoryProvider.overrideWithValue(
                          session.roster,
                        ),
                        ticketDepositRepositoryProvider.overrideWithValue(
                          session.roster,
                        ),
                        ticketReversalRepositoryProvider.overrideWithValue(
                          session.roster,
                        ),
                        ticketRefundRepositoryProvider.overrideWithValue(
                          session.roster,
                        ),
                        ticketRosterViewModelProvider.overrideWith2(
                          TicketRosterViewModel.new,
                        ),
                        ticketDepositViewModelProvider.overrideWith2(
                          (scope) => TicketDepositViewModel(
                            scope,
                            isCurrent: () =>
                                session.generation == generation &&
                                session.isCurrent(scope),
                          ),
                        ),
                        ticketReversalViewModelProvider.overrideWith2(
                          (scope) => TicketReversalViewModel(
                            scope,
                            isCurrent: () =>
                                session.generation == generation &&
                                session.isCurrent(scope),
                          ),
                        ),
                      ],
                      child: const _ActorNavigator(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ActorNavigator extends StatefulWidget {
  const _ActorNavigator();

  @override
  State<_ActorNavigator> createState() => _ActorNavigatorState();
}

class _ActorNavigatorState extends State<_ActorNavigator> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
    onPopWithResult: (_) => _navigator.currentState?.maybePop(),
    child: Navigator(
      key: _navigator,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => const _TicketManagementBody(),
      ),
    ),
  );
}

class _TicketManagementBody extends ConsumerWidget {
  const _TicketManagementBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(ticketPreviewSessionProvider);
    final actor = ref.watch(ticketAccountActorProvider(session.scope));
    final renderGeneration = session.generation;
    if (actor.role == TicketRole.outsider) {
      return const Scaffold(
        appBar: AppTopBar(title: '티켓 관리'),
        body: AppNotice(
          key: ValueKey('ticketAccess_denied'),
          message: '공연 참여 권한이 필요해요.\n합성 참여자를 선택해 주세요.',
        ),
      );
    }
    return Column(
      key: const ValueKey('ticketAccess_body'),
      children: [
        if (actor.canConfirmOnlineDeposit)
          const AppNotice(
            key: ValueKey('ticketAccess_onlineDeposit'),
            message: '온라인 입금 확인 담당자로 지정되었어요.',
          ),
        if (actor.canManageAccountOwner)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
            child: AppButton(
              key: const ValueKey('ticketAccess_manageOwner'),
              label: '계좌주인 지정·해제',
              variant: AppButtonVariant.weak,
              size: AppButtonSize.medium,
              onPressed: () {
                final scope = (
                  concertId: actor.concertId,
                  actorId: actor.actorId,
                );
                if (session.generation != renderGeneration ||
                    !session.isCurrent(scope)) {
                  return;
                }
                Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => TicketAccountOwnerView(
                      concertId: scope.concertId,
                      actorId: scope.actorId,
                      isCurrent: () =>
                          session.generation == renderGeneration &&
                          session.isCurrent(scope),
                    ),
                  ),
                );
              },
            ),
          ),
        Expanded(
          child: actor.canManageAccountOwner
              ? TicketPreviewWorkspace(
                  actorId: actor.actorId,
                  role: actor.role,
                  actorScope: session,
                  createdBuilder: (context, page, source) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x5,
                    children: [
                      TicketSharingEntry(
                        key: const ValueKey('ticketAccess_sharing'),
                        scope: session.pageScope,
                        isCurrent: () =>
                            session.generation == renderGeneration &&
                            session.isCurrent((
                              concertId: actor.concertId,
                              actorId: actor.actorId,
                            )),
                      ),
                      TicketSalesSection(
                        scope: (actor: session.pageScope, source: source),
                      ),
                      TicketRosterSection(scope: session.scope),
                    ],
                  ),
                )
              : TicketPageView(
                  actorId: actor.actorId,
                  role: actor.role,
                  actorScope: session,
                  createdBuilder: (_, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x5,
                    children: [
                      const AppNotice(
                        key: ValueKey('ticketAccess_memberSummary'),
                        message: '티켓 신청 페이지가 있어요. 설정과 판매 관리는 주최 대표자가 담당해요.',
                      ),
                      TicketRosterSection(scope: session.scope),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
