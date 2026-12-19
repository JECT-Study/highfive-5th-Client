import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/ticket_account_owner.dart';
import '../../models/ticket_role.dart';
import '../view_models/ticket_account_owner_view_model.dart';

/// 기능 단독 경로. 실제 티켓 목록을 흉내 내지 않고 담당자 영역만 표시한다.
class TicketAccountOwnerView extends StatelessWidget {
  const TicketAccountOwnerView({
    super.key,
    this.concertId = ticketPreviewConcertId,
    this.actorId = 'demo-guest',
    this.isCurrent,
  });

  final String concertId;
  final String actorId;
  final bool Function()? isCurrent;

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    key: ValueKey((concertId: concertId, actorId: actorId)),
    child: Navigator(
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppTopBar(
            title: '티켓관리',
            leading: AppIconButton(
              icon: const AppIcon(AppIcons.chevronLeft),
              tooltip: '뒤로 가기',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.x4),
              child: TicketAccountOwnerEntry(
                concertId: concertId,
                actorId: actorId,
                isCurrent: isCurrent,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Figma 1514:8786/1596:9496의 담당자 요약. 선택은 별도 시트에서 수행한다.
class TicketAccountOwnerEntry extends ConsumerWidget {
  const TicketAccountOwnerEntry({
    super.key,
    this.concertId = ticketPreviewConcertId,
    this.actorId = 'demo-guest',
    this.isCurrent,
  });

  final String concertId;
  final String actorId;
  final bool Function()? isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = (concertId: concertId, actorId: actorId);
    final snapshot = ref.watch(ticketAccountOwnerProvider(scope)).snapshot;
    if (snapshot.actor.role == TicketRole.outsider) {
      return const AppNotice(
        key: ValueKey('accountOwner_denied'),
        message: '참여 권한이 필요해요.\n공연 참여 여부를 확인해 주세요.',
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.fillNormal,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x3),
        child: Row(
          spacing: AppSpacing.x3,
          children: [
            Text('계좌 주인', style: context.textStyles.caption1Regular),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snapshot.owner?.label ?? '아직 지정하지 않았어요',
                    key: const ValueKey('accountOwner_current'),
                    style: context.textStyles.title2SemiBold,
                  ),
                  if (snapshot.owner case final owner?)
                    Text(owner.team, style: context.textStyles.caption1Regular),
                ],
              ),
            ),
            if (snapshot.actor.canManageAccountOwner)
              AppButton(
                key: const ValueKey('accountOwner_change'),
                label: '변경',
                size: AppButtonSize.small,
                variant: AppButtonVariant.weak,
                onPressed: () => showAppBottomSheet<void>(
                  context,
                  builder: (_) =>
                      _OwnerPicker(scope: scope, isCurrent: isCurrent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Figma 1596:9107/9239. 팀 필터를 바꿔도 같은 합성 사람의 선택을 유지한다.
class _OwnerPicker extends ConsumerWidget {
  const _OwnerPicker({required this.scope, this.isCurrent});
  final TicketOwnerScope scope;
  final bool Function()? isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ticketAccountOwnerProvider(scope));
    final vm = ref.read(ticketAccountOwnerProvider(scope).notifier);
    if (!state.snapshot.actor.canManageAccountOwner) {
      return const AppNotice(message: '지정 권한이 없어요.');
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x3,
        children: [
          const AppModalHeader(
            title: '계좌 주인 변경',
            subtitle: '온라인 입금을 확인할 사람 1명을 골라주세요.',
          ),
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            children: [
              for (final team in TicketOwnerTeam.values)
                AppChip(
                  key: ValueKey('accountOwner_team_${team.id}'),
                  label:
                      '${team.label} ${state.snapshot.members.where((m) => m.teams.contains(team)).length}',
                  selected: state.team == team,
                  onTap: () => vm.selectTeam(team),
                ),
            ],
          ),
          const AppNotice(
            message: '샘플 멤버 A는 두 가상 팀에 속해 있어요.\n어느 쪽에서 골라도 같은 사람으로 지정돼요.',
          ),
          Flexible(
            fit: FlexFit.loose,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final member in state.visibleMembers)
                    InkWell(
                      key: ValueKey('accountOwner_choice_${member.id}'),
                      onTap: () => vm.select(member.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.x2,
                        ),
                        child: Row(
                          spacing: AppSpacing.x3,
                          children: [
                            Container(
                              width: AppSpacing.x8,
                              height: AppSpacing.x8,
                              decoration: BoxDecoration(
                                color: context.colors.fillStrong,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    member.label,
                                    style: context.textStyles.title2SemiBold,
                                  ),
                                  Text(
                                    member.id == state.snapshot.owner?.id
                                        ? '현재 계좌 주인 · ${member.team}'
                                        : member.team,
                                    style: context.textStyles.caption1Regular,
                                  ),
                                ],
                              ),
                            ),
                            AppRadio(
                              selected: state.selectedId == member.id,
                              semanticLabel: '${member.label} 선택',
                              onTap: () => vm.select(member.id),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (state.failure != null)
            const AppNotice(
              key: ValueKey('accountOwner_error'),
              message: '지정하지 못했어요. 현재 권한과 선택한 참여자를 확인해 주세요.',
            ),
          SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.x2,
              children: [
                AppButton(
                  key: const ValueKey('accountOwner_assign'),
                  label: state.selectedMember == null
                      ? '참여자를 선택해 주세요'
                      : '${state.selectedMember!.label}님으로 변경',
                  onPressed: state.canAssign
                      ? () => _confirm(context, ref, state.selectedMember!)
                      : null,
                ),
                if (state.snapshot.owner != null)
                  AppButton(
                    key: const ValueKey('accountOwner_revoke'),
                    label: '해제하기',
                    variant: AppButtonVariant.weak,
                    onPressed: () {
                      if (!context.mounted || isCurrent?.call() == false) {
                        return;
                      }
                      vm.revoke();
                      if (ref
                              .read(ticketAccountOwnerProvider(scope))
                              .snapshot
                              .owner ==
                          null) {
                        final messenger = ScaffoldMessenger.of(context);
                        Navigator.of(context).pop();
                        messenger
                          ..clearSnackBars()
                          ..showSnackBar(
                            const SnackBar(content: Text('계좌 주인 지정을 해제했어요.')),
                          );
                      }
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    WidgetRef ref,
    TicketOwnerMember member,
  ) async {
    if (!context.mounted || isCurrent?.call() == false) return;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      barrierColor: context.colors.materialDimmer,
      builder: (_) => _OwnerConfirmation(member: member),
    );
    if (confirmed != true || !context.mounted || isCurrent?.call() == false) {
      return;
    }
    final current = ref.read(ticketAccountOwnerProvider(scope));
    if (current.selectedId != member.id || isCurrent?.call() == false) {
      return;
    }
    ref.read(ticketAccountOwnerProvider(scope).notifier).assign();
    if (ref.read(ticketAccountOwnerProvider(scope)).snapshot.owner?.id !=
        member.id) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text('${member.label}님을 계좌 주인으로 지정했어요.')),
      );
  }
}

/// Figma 1596:9361. 확인 전에는 저장소 명령을 호출하지 않는다.
class _OwnerConfirmation extends StatelessWidget {
  const _OwnerConfirmation({required this.member});
  final TicketOwnerMember member;

  @override
  Widget build(BuildContext context) => Dialog(
    key: const ValueKey('accountOwner_confirmation'),
    backgroundColor: context.colors.backgroundNormal,
    insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.x6),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.xxl),
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x3,
        children: [
          Center(
            child: Container(
              width: AppSpacing.x6 + AppSpacing.x5,
              height: AppSpacing.x6 + AppSpacing.x5,
              decoration: BoxDecoration(
                color: context.colors.fillStrong,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Text(
            '${member.label}님을 계좌 주인으로 지정할까요?',
            textAlign: TextAlign.center,
            style: context.textStyles.title2SemiBold,
          ),
          Text(
            member.team,
            textAlign: TextAlign.center,
            style: context.textStyles.caption1Regular,
          ),
          AppNotice(
            message:
                '온라인 입금 확인 권한이 ${member.label}님에게 넘어가요.\n'
                '이전 계좌 주인은 더 이상 온라인 입금을 확인할 수 없어요.',
          ),
          Row(
            spacing: AppSpacing.x2,
            children: [
              Expanded(
                child: AppButton(
                  key: const ValueKey('accountOwner_cancel'),
                  label: '취소',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.weak,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              Expanded(
                child: AppButton(
                  key: const ValueKey('accountOwner_confirm'),
                  label: '지정하기',
                  size: AppButtonSize.medium,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
