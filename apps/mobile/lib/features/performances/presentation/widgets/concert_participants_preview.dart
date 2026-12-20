import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_team_avatar.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_lineup_unavailable.dart';
import '../../models/concert_status.dart';
import '../../models/recruitment_status.dart';
import '../providers/concert_participants_providers.dart';
import '../providers/concert_detail_providers.dart';
import '../../models/concert_access.dart';
import '../view_models/concert_management_view_model.dart';
import 'concert_participant_remove_button.dart';
import 'concert_section.dart';
import 'concert_setlist_preview.dart';
import 'concert_thumbnail.dart';

/// 정보 탭의 참여 밴드 미리보기 (Figma `참여 밴드` Section, 2217:123297). 팀 수·빈자리·프로필을 보여 주고 주최 대표자에게만 편집을 제공한다.
/// 아래 라인업의 "팀 추가하기"도 주최 대표자에게만 빈 자리를 채우는 기존 경로로 연다.
/// 참여 팀 멤버가 아니거나 공연이 없으면(403·404) 공연 페이지가 내용을 통째로 막는다.
class ConcertParticipantsPreview extends ConsumerStatefulWidget {
  const ConcertParticipantsPreview({
    super.key,
    required this.concertId,
    this.recruitTeamCount,
    this.readOnly = false,
    this.onBandTap,
    this.recruiting = false,
    this.onStartRecruitPost,
    this.onOpenReceivedInquiries,
  });

  final int concertId;
  final bool readOnly;
  final int? recruitTeamCount;
  final ValueChanged<int>? onBandTap;
  final bool recruiting;

  /// "팀 추가하기"가 여는 기존 경로. 공고가 없으면 공고 작성, 모집 중이면 받은 문의다.
  final VoidCallback? onStartRecruitPost;
  final VoidCallback? onOpenReceivedInquiries;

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
    final concertId = widget.concertId;
    final provider = concertParticipantsProvider(widget.concertId);
    ref.listen(provider, (_, next) {
      if (_retrying && (!next.isLoading || next.retrying)) {
        setState(() => _retrying = false);
      }
    });
    final participants = ref.watch(
      provider.select(
        (state) => (roster: state.asData?.value, error: state.error),
      ),
    );
    final detail = ref.watch(
      concertDetailProvider(widget.concertId)
          .select((state) => state.asData?.value),
    );
    final canManage =
        !widget.readOnly && detail != null && ConcertAccess(detail).canManage;
    final command = ref.watch(
      concertManagementViewModelProvider(widget.concertId),
    );
    final teams = participants.roster?.teams
        .where((team) => !command.removedBandIds.contains(team.bandId))
        .toList();
    void openBand(int bandId) {
      if (!mounted ||
          widget.concertId != concertId ||
          !identical(ref.read(provider).asData?.value, participants.roster) ||
          !identical(
            ref.read(concertDetailProvider(concertId)).asData?.value,
            detail,
          )) {
        return;
      }
      _openBand(bandId);
    }

    // 공연 다크 시안(Profile 2217:123308)의 색 역할: 주최 배지 Blue-400(#59595D), 모집 중 이름 Label/Assistive.
    // 라이트 팔레트에는 같은 값의 의미 토큰이 없어 기존 색을 둔다.
    final concertDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.colors;
    String? summary;
    var openSlots = 0;
    final Widget content;
    if (participants.error is ConcertLineupUnavailable) {
      content = const EmptyView(message: '참여 밴드 정보는 준비 중이에요');
    } else if (participants.error != null) {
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
        (participants.roster?.emptySlotCount ?? 0) == 0) {
      content = const EmptyView(message: '아직 참여한 밴드가 없어요');
    } else {
      final recruitCount = widget.recruitTeamCount;
      final serverSlots = participants.roster?.emptySlotCount;
      openSlots = widget.readOnly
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
      final onBandTap = _editing && canManage ? null : widget.onBandTap;
      content = Wrap(
        spacing: AppSpacing.x4,
        runSpacing: AppSpacing.x4,
        children: [
          for (final team in teams)
            Stack(
              clipBehavior: Clip.none,
              children: [
                Semantics(
                  button: onBandTap != null,
                  label: '${team.name} 셋리스트',
                  child: InkWell(
                    onTap: onBandTap == null
                        ? null
                        : () => openBand(team.bandId),
                    child: ShowTeamAvatar(
                      name: team.name,
                      hostLabel: team.isHost ? '주최' : null,
                      hostBadgeColor: concertDark
                          ? colors.interactionInactive
                          : null,
                      image: concertBandThumbnail(
                        context,
                        team.profileImageUrl,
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
              recruitingNameColor: concertDark ? colors.labelAssistive : null,
            ),
        ],
      );
    }
    final editToggle = canManage && teams != null && participants.error == null
        ? _EditToggle(
            editing: _editing,
            onPressed: command.submitting
                ? null
                : () => setState(() => _editing = !_editing),
          )
        : null;
    final preview = ConcertSection(
      title: '참여 밴드',
      summary: summary,
      trailing: editToggle,
      trailingTouchArea: editToggle != null,
      child: content,
    );
    if (teams == null || participants.error != null) return preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        preview,
        ConcertSetlistPreview(
          key: ValueKey(widget.concertId),
          teams: teams,
          onBandTap: widget.onBandTap == null || (_editing && canManage)
              ? null
              : openBand,
          showPendingSlot: openSlots > 0,
          onAddTeam: switch (detail) {
            final detail? when canManage && openSlots > 0 => _addTeamRoute(
              detail,
            ),
            _ => null,
          },
        ),
      ],
    );
  }

  void _openBand(int bandId) {
    if (!mounted) return;
    final detail = ref
        .read(concertDetailProvider(widget.concertId))
        .asData
        ?.value;
    final command = ref.read(
      concertManagementViewModelProvider(widget.concertId),
    );
    final participants = ref.read(
      concertParticipantsProvider(widget.concertId),
    );
    if ((_editing &&
            !widget.readOnly &&
            detail != null &&
            ConcertAccess(detail).canManage) ||
        command.submitting ||
        command.removedBandIds.contains(bandId) ||
        participants.isLoading ||
        participants.hasError ||
        participants.asData?.value.teams.any((team) => team.bandId == bandId) !=
            true) {
      return;
    }
    widget.onBandTap?.call(bandId);
  }

  /// 빈 자리를 채우는 기존 경로. 공고가 없으면 공고 작성, 모집 중인 공고면 받은 문의다.
  /// 종료·알 수 없는 공연과 마감·알 수 없는 공고는 열지 않는다. 합류 허용은 서버가 최종 판단한다.
  VoidCallback? _addTeamRoute(ConcertDetail detail) => switch (detail.status) {
    ConcertStatus.ended || ConcertStatus.unknown => null,
    _ => switch (detail.recruitment?.status) {
      null => widget.onStartRecruitPost,
      RecruitmentStatus.recruiting => widget.onOpenReceivedInquiries,
      RecruitmentStatus.closed || RecruitmentStatus.unknown => null,
    },
  };
}

/// Figma `참여 밴드`의 편집 표시 (TagSquare, 2217:123306). 칩은 시안 크기로 두고 누르는 영역만 44로 넓힌다.
/// 시안의 편집 중 화면도 같은 "편집" 칩이다. 문구는 그대로 두고 편집 중인지는 접근성 토글 상태로 알린다.
class _EditToggle extends StatelessWidget {
  const _EditToggle({required this.editing, required this.onPressed});

  final bool editing;
  final VoidCallback? onPressed;

  static const _touchSize = 44.0; // 탭 영역 최소 44 (pr-checklist A8)

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: editing,
      enabled: onPressed != null,
      child: GestureDetector(
        key: const ValueKey('concert_participantsEdit'),
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _touchSize,
            minHeight: _touchSize,
          ),
          // 칩은 헤더 줄 오른쪽 끝에 붙이고 위아래 가운데에 둔다.
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            heightFactor: 1,
            child: AppTag(
              label: '편집',
              size: AppTagSize.large,
              foregroundColor: onPressed == null
                  ? context.colors.labelAlternative
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
