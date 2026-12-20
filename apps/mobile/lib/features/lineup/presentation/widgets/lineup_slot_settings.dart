import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/show/show_lineup_item.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/lineup.dart';
import '../view_models/lineup_view_models.dart';
import '../providers/lineup_providers.dart';
import 'lineup_formats.dart';

/// 팀 순서는 저장 전까지 초안이며, 팀의 셋리스트는 별도 편집 화면에서 저장한다.
class LineupSlotSettings extends StatefulWidget {
  const LineupSlotSettings({
    super.key,
    required this.teams,
    required this.targetIndex,
    required this.concertId,
    required this.onEditSetlist,
  });

  final List<LineupTeam> teams;
  final int targetIndex;
  final int concertId;
  final Future<void> Function(int bandId) onEditSetlist;

  static const backKey = ValueKey('lineupSlot_back');
  static const pickerKey = ValueKey('lineupSlot_picker');
  static const saveKey = ValueKey('lineupSlot_save');
  static const editSetlistKey = ValueKey('lineupSlot_editSetlist');
  static const loadKey = ValueKey('lineupSlot_load');
  static ValueKey<String> optionKey(int bandId) =>
      ValueKey('lineupSlot_option_$bandId');

  @override
  State<LineupSlotSettings> createState() => _LineupSlotSettingsState();
}

class _LineupSlotSettingsState extends State<LineupSlotSettings> {
  LineupTeam? _selected;

  Future<void> _pick() async {
    var draft = _selected;
    final selected = await showAppBottomSheet<LineupTeam>(
      context,
      builder: (context) => Flexible(
        child: StatefulBuilder(
          builder: (context, update) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x3,
            children: [
              AppModalHeader(
                title: '참여 밴드 불러오기',
                subtitle: '${widget.targetIndex + 1}번째 순서에 공연할 밴드를 골라주세요.',
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    spacing: AppSpacing.x2,
                    children: [
                      for (final team in widget.teams)
                        Semantics(
                          selected: draft == team,
                          child: _BandRow(
                            key: LineupSlotSettings.optionKey(team.band.bandId),
                            team: team,
                            selected: draft == team,
                            onTap: () => update(() => draft = team),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              AppButton(
                key: LineupSlotSettings.loadKey,
                label: '불러오기',
                onPressed: draft == null
                    ? null
                    : () => Navigator.of(context).pop(draft),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) setState(() => _selected = selected);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      appBar: AppTopBar(
        title: '라인업 ${widget.targetIndex + 1}번째',
        leading: AppIconButton(
          key: LineupSlotSettings.backKey,
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '취소',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: AppSpacing.x5),
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.x5,
            top: AppSpacing.x5,
            right: AppSpacing.x5,
          ),
          child: AppButton(
            key: LineupSlotSettings.saveKey,
            label: '저장',
            onPressed: selected == null
                ? null
                : () => Navigator.of(context).pop(selected.band.bandId),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.x5),
          children: [
            _Panel(
              child: Text(
                '공연 순서  ${widget.targetIndex + 1}번째',
                style: context.textStyles.caption1Medium,
              ),
            ),
            const SizedBox(height: AppSpacing.x5),
            Row(
              children: [
                Expanded(
                  child: Text('공연할 밴드', style: context.textStyles.body1Bold),
                ),
                if (selected != null)
                  TextButton(
                    key: LineupSlotSettings.pickerKey,
                    onPressed: _pick,
                    child: const Text('변경'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.x2),
            if (selected == null)
              _Panel(
                child: TextButton(
                  key: LineupSlotSettings.pickerKey,
                  onPressed: _pick,
                  child: const Padding(
                    padding: EdgeInsets.all(AppSpacing.x4),
                    child: Text(
                      '+ \n참여 밴드에서 불러오기',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              ShowLineupItem(
                name: selected.band.name,
                details: [
                  genreNames(selected.band),
                  '${selected.band.memberCount}명',
                ],
                image: selected.band.profileImageUrl == null
                    ? null
                    : NetworkImage(selected.band.profileImageUrl!),
              ),
            const SizedBox(height: AppSpacing.x5),
            Text('셋리스트', style: context.textStyles.body1Bold),
            const SizedBox(height: AppSpacing.x2),
            if (selected == null)
              const _Panel(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.x5),
                  child: Text('밴드를 먼저 불러와주세요.', textAlign: TextAlign.center),
                ),
              )
            else
              _SelectedSetlist(
                concertId: widget.concertId,
                team: selected,
                onEdit: () {
                  if (ModalRoute.of(context)?.isCurrent == true) {
                    widget.onEditSetlist(selected.band.bandId);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectedSetlist extends ConsumerWidget {
  const _SelectedSetlist({
    required this.concertId,
    required this.team,
    required this.onEdit,
  });

  final int concertId;
  final LineupTeam team;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (concertId: concertId, bandId: team.band.bandId);
    final supported = ref
        .watch(lineupRepositoryProvider)
        .supportsEditing(concertId, bandId: team.band.bandId);
    final state = supported ? ref.watch(setlistProvider(key)) : null;
    final setlist = state?.asData?.value;
    final canEdit =
        setlist?.canEdit == true &&
        state != null &&
        !state.isLoading &&
        !state.hasError;
    final titles =
        setlist?.songs.map((song) => song.songTitle) ?? team.setlistPreview;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.x3),
            child: Text(
              titles.isEmpty ? '아직 셋리스트가 없어요.' : titles.join('\n'),
              textAlign: TextAlign.center,
              style: context.textStyles.body1Regular,
            ),
          ),
          if (canEdit)
            AppButton(
              key: LineupSlotSettings.editSetlistKey,
              label: titles.isEmpty ? '곡 추가' : '셋리스트 편집',
              variant: AppButtonVariant.weak,
              onPressed: onEdit,
            ),
          if (state?.hasError == true && state?.isLoading == false)
            TextButton(
              onPressed: () => ref.read(setlistProvider(key).notifier).retry(),
              child: const Text('셋리스트 다시 불러오기'),
            ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.x3),
    decoration: BoxDecoration(
      color: context.colors.backgroundAlternative,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: child,
  );
}

class _BandRow extends StatelessWidget {
  const _BandRow({
    super.key,
    required this.team,
    required this.selected,
    required this.onTap,
  });

  final LineupTeam team;
  final bool selected;
  final VoidCallback onTap;

  static const _avatarSize = 40.0; // CircleAvatar 기본 지름

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.backgroundAlternative,
    borderRadius: BorderRadius.circular(AppRadius.md),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x3),
        child: Row(
          spacing: AppSpacing.x3,
          children: [
            CircleAvatar(
              radius: _avatarSize / 2,
              backgroundColor: context.colors.fillStrong,
              backgroundImage: team.band.profileImageUrl == null
                  ? null
                  : thumbnailImage(
                      context,
                      NetworkImage(team.band.profileImageUrl!),
                      _avatarSize,
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    team.band.name,
                    style: context.textStyles.body1Bold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${genreNames(team.band)} · ${team.band.memberCount}명',
                    style: context.textStyles.caption1Medium.copyWith(
                      color: context.colors.labelAlternative,
                    ),
                  ),
                ],
              ),
            ),
            // 줄 전체가 눌리므로 라디오는 모양만 빌려 쓴다. 고르지 않은 줄도 빈 라디오를 두어 높이를 맞춘다.
            ExcludeSemantics(child: AppRadio(selected: selected, onTap: null)),
          ],
        ),
      ),
    ),
  );
}
