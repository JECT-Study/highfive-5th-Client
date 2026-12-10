import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_team_avatar.dart';
import '../../models/concert_lineup_unavailable.dart';
import '../providers/concert_participants_providers.dart';
import '../providers/concert_detail_providers.dart';
import '../../models/concert_access.dart';
import '../view_models/concert_management_view_model.dart';
import 'concert_participant_remove_button.dart';
import 'concert_section.dart';
import 'concert_setlist_preview.dart';

/// 정보 탭의 참여 밴드 미리보기 (Figma `참여 밴드` Section, 2217:123297). 팀 수·빈자리·프로필을 보여 주고 주최 대표자에게만 편집을 제공한다.
/// 참여 팀 멤버가 아니거나 공연이 없으면(403·404) 공연 페이지가 내용을 통째로 막는다.
class ConcertParticipantsPreview extends ConsumerStatefulWidget {
  const ConcertParticipantsPreview({
    super.key,
    required this.concertId,
    this.recruitTeamCount,
    this.readOnly = false,
    this.onBandTap,
    this.teamDurationBuilder,
    this.recruiting = false,
  });

  final int concertId;
  final bool readOnly;
  final int? recruitTeamCount;
  final ValueChanged<int>? onBandTap;
  final Widget Function(int bandId)? teamDurationBuilder;
  final bool recruiting;

  @override
  ConsumerState<ConcertParticipantsPreview> createState() =>
      _ConcertParticipantsPreviewState();
}

class _ConcertParticipantsPreviewState
    extends ConsumerState<ConcertParticipantsPreview> {
  // 요약 수는 정확히 유지하되, 큰 목표 수로 수만 개의 자리 위젯을 한 번에 만들지 않는다.
  static const _maxVisibleOpenSlots = 5;

  /// 다시 시도로 보낸 요청의 결과를 기다리는 중. 자동 재시도 대기와 상태 값이 같아 화면이 따로 기억한다.
  var _retrying = false;
  var _editing = false;

  @override
  Widget build(BuildContext context) {
    final provider = concertParticipantsProvider(widget.concertId);
    ref.listen(provider, (_, next) {
      if (_retrying && (!next.isLoading || next.retrying)) {
        setState(() => _retrying = false);
      }
    });
    final participants = ref.watch(provider);
    final detail = ref
        .watch(concertDetailProvider(widget.concertId))
        .asData
        ?.value;
    final canManage =
        !widget.readOnly && detail != null && ConcertAccess(detail).canManage;
    final command = ref.watch(
      concertManagementViewModelProvider(widget.concertId),
    );
    final teams = participants.value?.teams
        .where((team) => !command.removedBandIds.contains(team.bandId))
        .toList();
    String? summary;
    final Widget content;
    if (participants.error is ConcertLineupUnavailable) {
      content = const EmptyView(message: '참여 밴드 정보는 준비 중이에요');
    } else if (participants.hasError) {
      // 자동 재시도를 기다리는 동안과 갱신이 실패한 뒤에도 이전 목록 대신 실패를 알리고 다시 시도하게 한다.
      content = ErrorView(
        message: '참여 밴드를 불러오지 못했어요. 다시 시도해 주세요.',
        actionLabel: '다시 시도',
        loading: _retrying,
        onAction: () {
          setState(() => _retrying = true);
          ref.invalidate(provider);
        },
      );
    } else if (teams == null) {
      content = const LoadingView();
    } else if (teams.isEmpty &&
        (participants.value?.emptySlotCount ?? 0) == 0) {
      content = const EmptyView(message: '아직 참여한 밴드가 없어요');
    } else {
      final recruitCount = widget.recruitTeamCount;
      final serverSlots = participants.value?.emptySlotCount;
      final openSlots = widget.readOnly
          ? 0
          : serverSlots ??
                (recruitCount == null
                    ? 0
                    : math.max(
                        0,
                        recruitCount -
                            teams.where((team) => !team.isHost).length,
                      ));
      if (widget.readOnly) {
        summary = '총 ${teams.length}팀';
      } else if (serverSlots != null || recruitCount != null) {
        // 모집 목표에는 주최 팀이 포함되지 않는다. 삭제된 밴드도 서버의 차지한 자리 수에는 포함된다.
        final total = recruitCount == null
            ? teams.length + openSlots
            : recruitCount + 1;
        summary = openSlots == 0
            ? '총 $total팀'
            : widget.recruiting
            ? '총 $total팀 · $openSlots팀 더 들어와야 해요'
            : '총 $total팀 · 빈 자리 $openSlots팀';
      }
      final onBandTap = widget.onBandTap;
      content = Wrap(
        spacing: AppSpacing.x4,
        runSpacing: AppSpacing.x4,
        children: [
          for (final team in teams)
            Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: canManage
                      ? const EdgeInsets.only(
                          top: AppSpacing.x3,
                          right: AppSpacing.x3,
                        )
                      : EdgeInsets.zero,
                  child: Semantics(
                    button: onBandTap != null,
                    label: '${team.name} 밴드 프로필',
                    child: InkWell(
                      onTap: onBandTap == null
                          ? null
                          : () => onBandTap(team.bandId),
                      child: ShowTeamAvatar(
                        name: team.name,
                        hostLabel: team.isHost ? '주최' : null,
                        image: switch (team.profileImageUrl) {
                          final url? => NetworkImage(url),
                          null => null,
                        },
                      ),
                    ),
                  ),
                ),
                if (_editing && canManage)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: ConcertParticipantRemoveButton(
                      concertId: widget.concertId,
                      participant: team,
                    ),
                  ),
              ],
            ),
          for (var i = 0; i < math.min(openSlots, _maxVisibleOpenSlots); i++)
            ShowTeamAvatar(
              name: widget.recruiting ? '모집 중' : '빈 자리',
              recruiting: true,
            ),
        ],
      );
    }
    final preview = ConcertSection(
      title: '참여 밴드',
      summary: summary,
      trailing: canManage && teams != null && !participants.hasError
          ? AppButton(
              key: const ValueKey('concert_participantsEdit'),
              label: _editing ? '완료' : '편집',
              size: AppButtonSize.small,
              variant: AppButtonVariant.weak,
              onPressed: command.submitting
                  ? null
                  : () => setState(() => _editing = !_editing),
            )
          : null,
      child: content,
    );
    if (teams == null || participants.hasError) return preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        preview,
        ConcertSetlistPreview(
          key: ValueKey(widget.concertId),
          teams: teams,
          teamDurationBuilder: widget.teamDurationBuilder,
        ),
      ],
    );
  }
}
