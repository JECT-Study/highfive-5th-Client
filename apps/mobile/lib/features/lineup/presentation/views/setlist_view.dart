import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_shadows.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/lineup.dart';
import '../../models/setlist_limits.dart';
import '../view_models/lineup_view_models.dart';
import '../widgets/lineup_feedback.dart';
import '../widgets/lineup_formats.dart';
import '../widgets/setlist_band_card.dart';
import '../widgets/song_add_sheet.dart';
import '../widgets/song_row.dart';

/// 한 팀의 셋리스트 (Figma 보기 `라인업->각 밴드 셋리스트 페이지` 2217:124273,
/// 편집 `셋리스트-편집` 2217:124234, 빈 상태 `셋리스트-아직 추가하지 않았을 때` 2217:124309,
/// 지난 공연 `라인업-지난공연_직접 입력한 곡만 남김` 2730:34272·`직접 입력한 곡 없음` 2726:34681).
///
/// 편집(곡 추가·빼기·순서 바꾸기)은 화면 안 초안에서만 하고, "완료"에서 목록 전체를 한 번 저장한다 (명세 1.8).
/// 입력값이 거절되면 초안을 유지한다. 권한이 바뀌거나 저장 결과를 확인할 수 없으면 다시 조회한다.
/// "편집"·"곡 추가"는 `canEdit`(그 밴드의 멤버)일 때만 보인다. 최종 권한은 서버가 판단한다.
class SetlistView extends ConsumerStatefulWidget {
  const SetlistView({
    super.key,
    required this.concertId,
    required this.bandId,
    this.onExit,
    this.canPopRoute = false,
    this.editOnOpen = false,
    this.onOpenBandProfile,
    this.concertEnded = false,
  });

  final int concertId;
  final int bandId;
  final VoidCallback? onExit;

  /// 시트용 내부 Navigator 바깥에 이전 페이지가 있는지 라우터가 알려 준다.
  final bool canPopRoute;

  /// 순서 설정이 현재 팀의 편집 권한을 조회한 뒤 여는 편집 전용 화면.
  final bool editOnOpen;
  final VoidCallback? onOpenBandProfile;

  /// 공연이 끝나면 서버가 검색해서 넣은 곡을 지우고 직접 입력한 곡만 남긴다.
  /// 그래서 목록 제목을 "직접 입력한 곡"으로 바꾸고, 남은 곡이 없으면 "셋리스트가 없어요"만 보인다.
  final bool concertEnded;

  static const backKey = ValueKey('setlist_back');
  static const editKey = ValueKey('setlist_edit');
  static const doneKey = ValueKey('setlist_done');
  static const loadingKey = ValueKey('setlist_loading');
  static const errorKey = ValueKey('setlist_error');
  static const retryKey = ValueKey('setlist_retry');
  static const emptyKey = ValueKey('setlist_empty');
  static const emptyAddKey = ValueKey('setlist_emptyAdd');
  static const addSongKey = ValueKey('setlist_addSong');
  static const songListTitleKey = ValueKey('setlist_songListTitle');
  static const songCountKey = ValueKey('setlist_songCount');
  static const addedNoticeKey = ValueKey('setlist_addedNotice');

  /// 직접 입력한 곡을 넣었다는 안내가 보이는 시간.
  static const addedNoticeDuration = Duration(seconds: 3);
  static ValueKey<String> songKey(int index) => ValueKey('setlist_song_$index');
  static ValueKey<String> dragHandleKey(int index) =>
      ValueKey('setlist_dragHandle_$index');
  static ValueKey<String> removeKey(int index) =>
      ValueKey('setlist_remove_$index');

  @override
  ConsumerState<SetlistView> createState() => _SetlistViewState();
}

/// 편집 중인 곡 한 줄. 같은 곡이 두 번 있어도 줄을 구분하도록 화면 안 번호를 붙인다.
class _DraftSong {
  const _DraftSong(this.id, this.song);

  final int id;
  final LineupSong song;
}

class _SetlistViewState extends ConsumerState<SetlistView> {
  /// 편집 초안. null이면 보기 모드.
  List<_DraftSong>? _draft;
  int _nextDraftId = 0;

  /// 직접 입력한 곡을 넣었다는 안내. 넣은 그 초안에서만 보이고 쌓이지 않는다.
  ({List<_DraftSong> draft, String title})? _addedNotice;
  Timer? _noticeTimer;

  SetlistKey get _key => (concertId: widget.concertId, bandId: widget.bandId);

  bool get _saving => ref.read(setlistWriteProvider(_key)).isSaving;

  @override
  void initState() {
    super.initState();
    if (widget.editOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final state = ref.read(setlistProvider(_key));
        final setlist = state.asData?.value;
        if (setlist != null && !state.isLoading && !state.hasError) {
          _startEditing(setlist, openSongSheet: setlist.songs.isEmpty);
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 다른 화면이 위에 올라오면 알림을 버려, 돌아왔을 때 다시 보이지 않게 한다.
    if (ModalRoute.of(context)?.isCurrent == false) {
      _noticeTimer?.cancel();
      _addedNotice = null;
    }
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  void _showAddedNotice(List<_DraftSong> draft, String title) {
    _noticeTimer?.cancel();
    setState(() => _addedNotice = (draft: draft, title: title));
    _noticeTimer = Timer(SetlistView.addedNoticeDuration, () {
      if (mounted) setState(() => _addedNotice = null);
    });
  }

  _DraftSong _draftOf(LineupSong song) => _DraftSong(_nextDraftId++, song);

  void _startEditing(BandSetlist setlist, {bool openSongSheet = false}) {
    if (!setlist.canEdit || _saving) return;
    setState(() => _draft = [for (final song in setlist.songs) _draftOf(song)]);
    if (openSongSheet) _openSongSheet();
  }

  /// 초안을 닫고 편집을 시작한 화면으로 돌아간다. 저장 중에는 결과를 기다린다.
  void _finishEditing() {
    if (_saving) return;
    if (widget.editOnOpen) {
      Navigator.of(context).pop();
    } else {
      setState(() => _draft = null);
    }
  }

  void _removeSong(int index) {
    final draft = _draft;
    // 줄을 다시 그리기 전에 두 번 눌러도 없는 줄을 지우지 않게 한다.
    if (draft == null || index >= draft.length) return;
    setState(() => draft.removeAt(index));
  }

  /// [newIndex]는 옮길 줄을 뺀 뒤의 위치다 (`onReorderItem`).
  void _moveSong(int oldIndex, int newIndex) {
    final draft = _draft;
    if (draft == null) return;
    setState(() => draft.insert(newIndex, draft.removeAt(oldIndex)));
  }

  Future<void> _openSongSheet() async {
    final draft = _draft;
    final setlist = ref.read(setlistProvider(_key)).value;
    if (draft == null ||
        draft.length >= maxSetlistSongs ||
        setlist == null ||
        !setlist.canEdit ||
        _saving) {
      return;
    }
    String? addedManualTitle;
    await showSongAddSheet(
      context,
      concertId: widget.concertId,
      bandName: setlist.band.name,
      addedTrackIds: {for (final entry in draft) ?entry.song.trackId},
      onAdd: (song) {
        if (!mounted ||
            !identical(_draft, draft) ||
            draft.length >= maxSetlistSongs ||
            ref.read(setlistProvider(_key)).value?.canEdit != true) {
          return false;
        }
        setState(() => draft.add(_draftOf(song)));
        // 검색해서 고른 곡은 줄에 "추가됨"이 보이므로 직접 입력한 곡만 알린다.
        if (song.type != SongType.searched) addedManualTitle = song.songTitle;
        return draft.length < maxSetlistSongs;
      },
    );
    final title = addedManualTitle;
    if (title != null && mounted && identical(_draft, draft)) {
      _showAddedNotice(draft, title);
    }
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null) return;
    final saved = await ref.read(setlistProvider(_key).notifier).save([
      for (final entry in draft) entry.song,
    ]);
    if (mounted && saved && _draft != null) _finishEditing();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(setlistProvider(_key));
    ref.listen(setlistProvider(_key), (_, next) {
      if (_draft != null && (next.hasError || next.value?.canEdit == false)) {
        setState(() => _draft = null);
      }
    });
    final saving = ref.watch(
      setlistWriteProvider(_key).select((write) => write.isSaving),
    );
    ref.listen(setlistWriteProvider(_key), (previous, next) {
      // 저장이 끝났는데 오류·안내가 남았으면 한 번 알린다.
      if (previous?.isSaving != true || next.isSaving) return;
      if (next.error == null && next.message == null) return;
      showLineupToast(
        context,
        next.message ??
            failureMessage(next.error, '셋리스트를 저장하지 못했어요. 다시 시도해 주세요.'),
      );
    });

    final setlist = state.value;
    final failed = state.hasError && !state.isLoading;
    final draft = failed || setlist?.canEdit != true ? null : _draft;
    final editing = draft != null;
    final notice = _addedNotice;
    final noticeTitle = editing && identical(notice?.draft, draft)
        ? notice?.title
        : null;

    final Widget? leading = editing
        ? AppIconButton(
            key: SetlistView.backKey,
            icon: const AppIcon(AppIcons.arrowBack),
            tooltip: '편집 취소',
            onPressed: saving ? null : _finishEditing,
          )
        : widget.onExit != null || Navigator.of(context).canPop()
        ? AppIconButton(
            key: SetlistView.backKey,
            icon: const AppIcon(AppIcons.arrowBack),
            tooltip: '뒤로',
            onPressed: widget.onExit ?? () => Navigator.of(context).maybePop(),
          )
        : null;
    final Widget? trailing = editing
        ? _TopBarTextButton(
            key: SetlistView.doneKey,
            label: '완료',
            onPressed: saving ? null : _save,
          )
        : setlist != null &&
              !failed &&
              setlist.canEdit &&
              setlist.songs.isNotEmpty
        ? _TopBarTextButton(
            key: SetlistView.editKey,
            label: '편집',
            // 다시 불러오는 중에는 최신 목록으로 편집하도록 기다린다.
            onPressed: saving || state.isLoading
                ? null
                : () => _startEditing(setlist),
          )
        : null;

    return PopScope(
      // 편집 중 뒤로 가기는 화면을 닫지 않고 편집만 취소한다.
      canPop:
          !editing &&
          (widget.canPopRoute ||
              widget.onExit == null ||
              Navigator.of(context).canPop()),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (editing) {
          _finishEditing();
        } else {
          widget.onExit?.call();
        }
      },
      child: Scaffold(
        appBar: AppTopBar(title: '셋리스트', leading: leading, trailing: trailing),
        body: SafeArea(
          top: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: _body(state, setlist, failed, draft, saving),
              ),
              if (noticeTitle != null)
                Positioned(
                  left: AppSpacing.x5,
                  right: AppSpacing.x5,
                  bottom: AppSpacing.x5,
                  // 알림이 덮은 줄의 빼기·끌기를 막지 않도록 터치는 아래로 통과시킨다.
                  child: IgnorePointer(
                    child: LineupAddedNotice(
                      key: SetlistView.addedNoticeKey,
                      title: noticeTitle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(
    AsyncValue<BandSetlist> state,
    BandSetlist? setlist,
    bool failed,
    List<_DraftSong>? draft,
    bool saving,
  ) {
    return failed
        ? LineupLoadFailure(
            key: SetlistView.errorKey,
            retryKey: SetlistView.retryKey,
            title: '셋리스트를 불러오지 못했어요.',
            message: failureMessage(state.error, '잠시 후 다시 시도해 주세요.'),
            onRetry: () => ref.read(setlistProvider(_key).notifier).retry(),
          )
        : setlist == null
        ? const LoadingView.cardList(key: SetlistView.loadingKey)
        : _content(setlist, draft, saving: saving);
  }

  Widget _content(
    BandSetlist setlist,
    List<_DraftSong>? draft, {
    required bool saving,
  }) {
    final bandName = setlist.band.name;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          // Figma `LineupCell`: 위 12, 양옆·아래 20
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x3,
            AppSpacing.x5,
            AppSpacing.x5,
          ),
          sliver: SliverToBoxAdapter(
            child: SetlistBandCard(
              band: setlist.band,
              onOpenProfile: saving ? null : widget.onOpenBandProfile,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: AppSectionDivider()),
        if (draft == null && setlist.songs.isEmpty)
          SliverToBoxAdapter(
            child: widget.concertEnded
                ? const _EndedEmptySetlist(key: SetlistView.emptyKey)
                : _EmptySetlist(
                    key: SetlistView.emptyKey,
                    onAdd: setlist.canEdit && !saving
                        ? () => _startEditing(setlist, openSongSheet: true)
                        : null,
                  ),
          )
        else ...[
          SliverToBoxAdapter(
            child: _SongListHeader(
              title: widget.concertEnded ? '직접 입력한 곡' : '곡 목록',
              songs: draft?.map((entry) => entry.song) ?? setlist.songs,
            ),
          ),
          if (draft == null)
            SliverList.builder(
              itemCount: setlist.songs.length,
              itemBuilder: (context, index) => _SongViewRow(
                index: index,
                song: setlist.songs[index],
                bandName: bandName,
              ),
            )
          else ...[
            SliverReorderableList(
              itemCount: draft.length,
              onReorderItem: _moveSong,
              proxyDecorator: _liftedRow,
              itemBuilder: (context, index) => _SongEditRow(
                key: ValueKey(draft[index].id),
                index: index,
                song: draft[index].song,
                bandName: bandName,
                enabled: !saving,
                onRemove: () => _removeSong(index),
              ),
            ),
            SliverPadding(
              // Figma: 목록 아래 12, 양옆 20
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x5,
                AppSpacing.x3,
                AppSpacing.x5,
                AppSpacing.x5,
              ),
              sliver: SliverToBoxAdapter(
                child: AppButton(
                  key: SetlistView.addSongKey,
                  label: draft.length >= maxSetlistSongs
                      ? '최대 $maxSetlistSongs곡'
                      : '곡 추가',
                  variant: AppButtonVariant.weak,
                  // Figma: 24 칸 가운데에 add20을 16으로 놓음
                  icon: const Center(
                    child: AppIcon(AppIcons.add20, size: _addIconSize),
                  ),
                  onPressed: saving || draft.length >= maxSetlistSongs
                      ? null
                      : _openSongSheet,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  static const _addIconSize = 16.0;

  /// 끌고 있는 줄을 바탕 위로 띄워 보인다 (시안 없음. 그림자 토큰을 쓴다).
  Widget _liftedRow(Widget child, int index, Animation<double> animation) {
    return DecoratedBox(
      decoration: const BoxDecoration(boxShadow: AppShadows.medium),
      child: Material(color: context.colors.backgroundNormal, child: child),
    );
  }
}

/// Figma `PlayList` 줄의 여백 (보기·편집 공통): 세로 14, 가로 20.
const _songRowPadding = EdgeInsets.symmetric(
  horizontal: AppSpacing.x5,
  vertical: AppSpacing.x3_5,
);

/// "곡 목록 · N곡" 줄 (Figma `List`의 첫 `Row`: 위 14, 아래 8, 양옆 20). 지난 공연은 "직접 입력한 곡"이다.
class _SongListHeader extends StatelessWidget {
  const _SongListHeader({required this.title, required this.songs});

  final String title;
  final Iterable<LineupSong> songs;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x3_5,
        AppSpacing.x5,
        AppSpacing.x2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              key: SetlistView.songListTitleKey,
              style: textStyles.body1SemiBold.copyWith(
                color: colors.labelNormal,
              ),
            ),
          ),
          Text(
            [
              '${songs.length}곡',
              if (setlistDurationSeconds(songs) case final int seconds)
                '총 ${formatDuration(seconds)}',
            ].join(' · '),
            key: SetlistView.songCountKey,
            style: textStyles.caption1Regular.copyWith(
              color: colors.labelNeutral,
            ),
          ),
        ],
      ),
    );
  }
}

/// 보기 모드 한 줄 (Figma `PlayList` 리스트): 순서 번호, 곡, 재생 시간.
class _SongViewRow extends StatelessWidget {
  const _SongViewRow({
    required this.index,
    required this.song,
    required this.bandName,
  });

  final int index;
  final LineupSong song;
  final String bandName;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final duration = song.durationSeconds;
    return SongRow(
      key: SetlistView.songKey(index),
      padding: _songRowPadding,
      leading: Text(
        '${index + 1}',
        style: textStyles.body1SemiBold.copyWith(color: colors.labelNormal),
      ),
      title: song.songTitle,
      subtitle: songSubtitle(song, bandName),
      imageUrl: song.albumImageUrl,
      trailing: duration == null
          ? null
          : Text(
              formatDuration(duration),
              style: textStyles.caption1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
    );
  }
}

/// 편집 모드 한 줄 (Figma `PlayList` 편집): 끌기 손잡이, 곡, 빼기.
class _SongEditRow extends StatelessWidget {
  const _SongEditRow({
    super.key,
    required this.index,
    required this.song,
    required this.bandName,
    required this.enabled,
    required this.onRemove,
  });

  final int index;
  final LineupSong song;
  final String bandName;

  /// 저장 중에는 끌기·빼기를 막는다.
  final bool enabled;
  final VoidCallback onRemove;

  /// Figma `menu`·`ban` 아이콘 크기.
  static const _iconSize = 24.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SongRow(
      key: SetlistView.songKey(index),
      padding: _songRowPadding,
      leading: ReorderableDragStartListener(
        key: SetlistView.dragHandleKey(index),
        index: index,
        enabled: enabled,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          child: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: Semantics(
              label: '순서 바꾸기',
              child: Center(
                child: AppIcon(
                  AppIcons.menu,
                  size: _iconSize,
                  color: colors.labelAssistive,
                ),
              ),
            ),
          ),
        ),
      ),
      title: song.songTitle,
      subtitle: songSubtitle(song, bandName),
      imageUrl: song.albumImageUrl,
      trailing: Semantics(
        button: true,
        enabled: enabled,
        label: '${song.songTitle} 빼기',
        onTap: enabled ? onRemove : null,
        excludeSemantics: true,
        child: GestureDetector(
          key: SetlistView.removeKey(index),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onRemove : null,
          child: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: Center(
              child: AppIcon(
                AppIcons.ban,
                size: _iconSize,
                color: colors.statusDestructive,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 곡이 없을 때 (Figma `InputImg`를 쓴 "곡 목록" 칸: 위아래 12, 양옆 20, 상자 높이 100).
/// 편집할 수 있으면 +와 함께 눌러서 곡 추가 시트를 열고, 아니면 안내만 보인다.
class _EmptySetlist extends StatelessWidget {
  const _EmptySetlist({super.key, required this.onAdd});

  final VoidCallback? onAdd;

  static const _boxHeight = 100.0; // Figma: Input 상자 높이

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final canAdd = onAdd != null;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x5,
        vertical: AppSpacing.x3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x1_5,
        children: [
          Text(
            '곡 목록',
            style: textStyles.body1SemiBold.copyWith(color: colors.labelNormal),
          ),
          Semantics(
            button: canAdd,
            child: Material(
              color: colors.backgroundAlternative,
              borderRadius: BorderRadius.circular(AppRadius.md),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: canAdd ? SetlistView.emptyAddKey : null,
                onTap: onAdd,
                child: SizedBox(
                  height: _boxHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: AppSpacing.x1_5,
                    children: [
                      if (canAdd)
                        AppIcon(AppIcons.add, color: colors.labelNeutral),
                      Text(
                        '아직 셋리스트가 없어요.',
                        style: textStyles.body1Medium.copyWith(
                          color: colors.labelNormal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 지난 공연에 직접 입력한 곡이 없을 때 (Figma 2726:34681: 구분선 아래 30, 양옆 20, 가운데 Title-1 Bold).
class _EndedEmptySetlist extends StatelessWidget {
  const _EndedEmptySetlist({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x7_5,
        AppSpacing.x5,
        AppSpacing.x5,
      ),
      child: Text(
        '셋리스트가 없어요',
        textAlign: TextAlign.center,
        style: context.textStyles.title1Bold.copyWith(
          color: context.colors.labelNormal,
        ),
      ),
    );
  }
}

/// Figma `Top` 오른쪽 글자 버튼 (편집·완료). 누르는 높이는 아이콘 버튼과 같게 둔다.
class _TopBarTextButton extends StatelessWidget {
  const _TopBarTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  static const _touchHeight = 44.0; // Figma: Top SuffixIcon 칸 높이

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: SizedBox(
          height: _touchHeight,
          child: Padding(
            // 상단 바 여백 6과 더해 Figma 오른쪽 여백 16이 된다.
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x2_5),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: context.textStyles.body1SemiBold.copyWith(
                  color: enabled ? colors.labelNormal : colors.labelDisable,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
