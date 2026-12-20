import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/live_account_owner_candidates.dart';
import '../../models/live_ticket_page.dart';
import '../view_models/live_ticket_page_view_model.dart';
import '../view_models/live_ticket_sales_view_model.dart';

/// 티켓 명단에서 보여 주는 온라인 입금 확인 담당자. 예금주 정보는 변경하지 않는다.
class LiveAccountOwnerRow extends StatelessWidget {
  const LiveAccountOwnerRow({
    super.key,
    required this.concertId,
    required this.page,
    required this.busy,
    this.onManagementChanged,
  });

  final int concertId;
  final LiveTicketPage page;
  final bool busy;
  final VoidCallback? onManagementChanged;

  @override
  Widget build(BuildContext context) {
    final owner = page.accountOwner;
    final style = context.textStyles.caption1Medium.copyWith(
      color: context.colors.labelAlternative,
    );
    final bands = owner?.bandNames.join(', ') ?? '';
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSelectionTokens.touchSize,
      ),
      child: Row(
        key: const ValueKey('liveTicketSales_owner'),
        spacing: AppSpacing.x2_5,
        children: [
          Text('계좌주인', style: style),
          Expanded(
            child: Text(
              owner == null
                  ? '미지정'
                  : [
                      owner.nickname ?? '이름 미등록',
                      if (bands.isNotEmpty) bands,
                    ].join(' · '),
              style: style,
            ),
          ),
          if (page.canManage)
            InkWell(
              key: const ValueKey('liveTicketSales_owners'),
              onTap: busy
                  ? null
                  : () {
                      if (ModalRoute.isCurrentOf(context) != true) return;
                      showAppBottomSheet<void>(
                        context,
                        scrollable: true,
                        builder: (_) => _OwnerSheet(
                          concertId: concertId,
                          page: page,
                          onManagementChanged: onManagementChanged,
                        ),
                      );
                    },
              child: SizedBox(
                height: AppSelectionTokens.touchSize,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.x0_5,
                  children: [
                    Text(owner == null ? '지정하기' : '변경하기', style: style),
                    RotatedBox(
                      quarterTurns: 2,
                      child: AppIcon(
                        AppIcons.chevronLeft,
                        size: AppSpacing.x4,
                        color: style.color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OwnerSheet extends ConsumerStatefulWidget {
  const _OwnerSheet({
    required this.concertId,
    required this.page,
    this.onManagementChanged,
  });

  final int concertId;
  final LiveTicketPage page;
  final VoidCallback? onManagementChanged;

  @override
  ConsumerState<_OwnerSheet> createState() => _OwnerSheetState();
}

class _OwnerSheetState extends ConsumerState<_OwnerSheet> {
  int? _bandId;
  int? _userId;
  bool _confirming = false;
  bool _saving = false;

  // 시트 위 확인창이 열린 중에도 페이지나 권한이 달라지면 두 모달을 차례로 닫는다.
  bool _isCurrent(BuildContext context, WidgetRef ref) {
    final page = ref.watch(liveTicketPageProvider(widget.concertId));
    if (!page.isLoading && identical(page.asData?.value, widget.page)) {
      return true;
    }
    if (ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.isCurrentOf(context) == true) {
          Navigator.pop(context);
        }
      });
    }
    return false;
  }

  Future<void> _confirm(
    LiveAccountOwnerBand band,
    LiveAccountOwnerMember member,
  ) async {
    if (_confirming || _saving || ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    _confirming = true;
    final name = member.nickname ?? '선택한 팀원';
    final previous = widget.page.accountOwner;
    final details = [
      [band.name, ...member.otherBandNames].join(', '),
      if (member.positions.isNotEmpty) member.positions.join(', '),
    ].join(' | ');
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: context.colors.materialDimmer,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          if (!_isCurrent(context, ref)) return const SizedBox.shrink();
          return AppDialog(
            adaptiveLayout: true,
            raisedSurface: true,
            icon: _Avatar(member, size: AppSelectionTokens.touchSize),
            title: '$name님을 계좌 주인으로 지정할까요?',
            message: details,
            notice: [
              '온라인 입금 확인 권한이 $name님에게 넘어가요.',
              if (previous != null)
                '${previous.nickname == null ? '이전 담당자' : '${previous.nickname}님'}은 더 이상 온라인 입금을 확인할 수 없어요.',
              '지금까지 처리한 입금 확인 기록은 그대로 남아요.',
            ].join('\n'),
            cancelLabel: '취소',
            confirmLabel: '지정하기',
          );
        },
      ),
    );
    _confirming = false;
    if (!mounted ||
        confirmed != true ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    setState(() => _saving = true);
    final changed = widget.onManagementChanged;
    changed?.call();
    final success = await ref
        .read(liveTicketSalesProvider(widget.concertId).notifier)
        .changeOwner(widget.page, member.id);
    changed?.call();
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    final page = ref
        .read(liveTicketPageProvider(widget.concertId))
        .asData
        ?.value;
    if (success &&
        page?.ticketPageId == widget.page.ticketPageId &&
        page?.accountOwner?.userId == member.id) {
      showAppToast(context, '$name님을 계좌 주인으로 지정했어요.');
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    if (!_saving && !_isCurrent(context, ref)) return const SizedBox.shrink();
    final provider = liveOwnerCandidatesProvider(widget.concertId);
    // 시안의 560 높이에서 공통 손잡이와 안전 여백을 뺀다. 조회·저장 중에도 높이를 유지한다.
    return SizedBox(
      height: math.min(
        494,
        math.max(300, MediaQuery.sizeOf(context).height * .74),
      ),
      child: _saving
          ? const LoadingView()
          : ref
                .watch(provider)
                .when(
                  skipLoadingOnRefresh: false,
                  loading: () => const LoadingView(),
                  error: (_, _) => ErrorView(
                    message: '계좌 주인으로 지정할 팀원을 불러오지 못했어요.',
                    actionLabel: '다시 불러오기',
                    actionKey: const ValueKey('liveTicketSales_reloadOwners'),
                    onAction: () => ref.invalidate(provider),
                  ),
                  data: _picker,
                ),
    );
  }

  Widget _picker(LiveAccountOwnerCandidates candidates) {
    final bands = candidates.bands.where((band) => band.members.isNotEmpty);
    if (bands.isEmpty) {
      return const AppNotice(message: '지정할 수 있는 참여 팀원이 없어요.');
    }
    final band = bands.where((b) => b.id == _bandId).firstOrNull ?? bands.first;
    final selectable = candidates.selectableUserIds
      ..remove(widget.page.accountOwner?.userId);
    final selected = band.members
        .where((m) => m.id == _userId && selectable.contains(m.id))
        .firstOrNull;
    final shared =
        selected ??
        band.members.where((m) => m.otherBandNames.isNotEmpty).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2_5,
      children: [
        const AppModalHeader(
          title: '계좌 주인 변경',
          subtitle: '온라인 입금을 확인할 사람 1명을 골라주세요.',
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: AppSpacing.x2,
            children: [
              for (final b in bands)
                AppChip(
                  key: ValueKey('liveTicketSales_band_${b.id}'),
                  label: '${b.name} ${b.members.length}',
                  selected: b.id == band.id,
                  onTap: () => setState(() {
                    _bandId = b.id;
                    if (!b.members.any((m) => m.id == _userId)) {
                      _userId = null;
                    }
                  }),
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(band.id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (shared != null && shared.otherBandNames.isNotEmpty) ...[
                  _SharedBands(band, shared),
                  const SizedBox(height: AppSpacing.x2),
                ],
                for (final member in band.members)
                  _Candidate(
                    key: ValueKey(
                      'liveTicketSales_owner_${band.id}_${member.id}',
                    ),
                    member: member,
                    selected: selected?.id == member.id,
                    onTap: selectable.contains(member.id)
                        ? () => setState(() => _userId = member.id)
                        : null,
                  ),
              ],
            ),
          ),
        ),
        AppButton(
          key: const ValueKey('liveTicketSales_confirmOwner'),
          label: selected == null
              ? '계좌 주인 변경'
              : '${selected.nickname ?? '선택한 팀원'}님으로 변경',
          onPressed: selected == null ? null : () => _confirm(band, selected),
        ),
      ],
    );
  }
}

class _SharedBands extends StatelessWidget {
  const _SharedBands(this.band, this.member);
  final LiveAccountOwnerBand band;
  final LiveAccountOwnerMember member;

  @override
  Widget build(BuildContext context) {
    final bands = [band.name, ...member.otherBandNames].join(', ');
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x3,
        vertical: AppSpacing.x2,
      ),
      decoration: BoxDecoration(
        color: context.colors.fillNormal,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.x0_5,
        children: [
          Text(
            '${member.nickname ?? '이 팀원'}님은 $bands 팀에 속해 있어요.',
            style: context.textStyles.caption1SemiBold,
          ),
          Text(
            '어느 팀에서 골라도 같은 사람으로 지정돼요.',
            style: context.textStyles.caption1Regular.copyWith(
              color: context.colors.labelAlternative,
            ),
          ),
        ],
      ),
    );
  }
}

class _Candidate extends StatelessWidget {
  const _Candidate({
    super.key,
    required this.member,
    required this.selected,
    this.onTap,
  });
  final LiveAccountOwnerMember member;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final info = [
      if (member.isLeader) '대표자',
      if (member.positions.isNotEmpty) member.positions.join(', '),
      if (member.otherBandNames.isNotEmpty)
        '${member.otherBandNames.join(', ')}에도 속해 있어요',
    ];
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.x0_5),
          child: Row(
            spacing: AppSpacing.x2_5,
            children: [
              _Avatar(member),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.x0_5,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.x2,
                      children: [
                        Text(
                          member.nickname ?? '이름 미등록',
                          style: context.textStyles.body1Bold,
                        ),
                        if (onTap == null)
                          const AppRoundTag(
                            label: '현재 계좌 주인',
                            size: AppRoundTagSize.small,
                          ),
                        if (member.otherBandNames.isNotEmpty)
                          AppRoundTag(
                            label: '${member.otherBandNames.length + 1}팀',
                            size: AppRoundTagSize.small,
                          ),
                      ],
                    ),
                    if (info.isNotEmpty)
                      Text(
                        info.join(' | '),
                        style: context.textStyles.caption1Regular.copyWith(
                          color: context.colors.labelAlternative,
                        ),
                      ),
                  ],
                ),
              ),
              AppRadio(selected: selected, onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.member, {this.size = AppSpacing.x8});
  final LiveAccountOwnerMember member;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = member.profileImageUrl;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: context.colors.fillStrong,
        child: url == null || url.isEmpty
            ? null
            : Image(
                image: thumbnailImage(context, NetworkImage(url), size),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
      ),
    );
  }
}
