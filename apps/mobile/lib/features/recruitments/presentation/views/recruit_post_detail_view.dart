import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/photo_viewer.dart';
import '../../../../shared/widgets/show/recruit_post_manage_sheet.dart';
import '../../../../shared/widgets/show/show_recruit_progress_card.dart';
import '../../../../shared/widgets/show/show_team_avatar.dart';
import '../../models/recruit_post_detail.dart';
import '../../models/recruit_post_failure.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_post_detail_view_model.dart';

/// 모집 공고 상세 (기능명세서 15). 공연 정보와 참여 밴드를 보인다. 마감된 공고도 열린다.
///
/// 아래 버튼은 세 가지다 (Figma):
/// - 내 공고 1957:11295: 공고 관리 · 받은 문의 보기
/// - 다른 팀 1958:19035: 찜 · 문의하기
/// - 마감 1959:19283: 찜 · 모집 마감된 공고예요(비활성)
class RecruitPostDetailView extends ConsumerStatefulWidget {
  const RecruitPostDetailView({
    super.key,
    required this.recruitPostId,
    required this.onBack,
    required this.onEdit,
    this.onInquire,
    this.onOpenReceivedInquiries,
    this.onOpenBand,
  });

  /// 주소의 공고 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 없는 공고 안내를 보인다.
  final int? recruitPostId;
  final VoidCallback onBack;

  /// 공고 수정 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다.
  final Future<void> Function(int concertId, int recruitPostId) onEdit;

  final Future<void> Function(RecruitPostDetail)? onInquire;
  final VoidCallback? onOpenReceivedInquiries;

  /// 참여 밴드를 누르면 그 밴드의 프로필을 연다. null이면 눌리지 않는다.
  final ValueChanged<int>? onOpenBand;

  static const manageKey = ValueKey('recruitPostDetail_manage');
  static const inquiriesKey = ValueKey('recruitPostDetail_inquiries');
  static const favoriteKey = ValueKey('recruitPostDetail_favorite');
  static const inquireKey = ValueKey('recruitPostDetail_inquire');

  @override
  ConsumerState<RecruitPostDetailView> createState() =>
      _RecruitPostDetailViewState();
}

class _RecruitPostDetailViewState extends ConsumerState<RecruitPostDetailView> {
  static const _missingMessage = '공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요.';

  /// 공고 관리 시트·팝업이 열려 있다. 두 번 눌러 겹쳐 열지 않는다.
  var _managing = false;
  var _inquiring = false;

  @override
  Widget build(BuildContext context) {
    final recruitPostId = widget.recruitPostId;
    final colors = context.colors;
    final state = recruitPostId == null
        ? null
        : ref.watch(recruitPostDetailProvider(recruitPostId));
    if (recruitPostId != null) {
      ref.listen(recruitPostDetailProvider(recruitPostId), _onChange);
    }
    final post = state?.post;

    return Scaffold(
      backgroundColor: colors.backgroundNormal,
      appBar: AppTopBar(
        title: '모집 공고',
        leading: AppIconButton(
          key: const ValueKey('recruitPostDetail_back'),
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: widget.onBack,
        ),
      ),
      body: post != null
          ? _Body(post: post, onOpenBand: widget.onOpenBand)
          : SafeArea(
              top: false,
              child: switch (state) {
                null => _missing(),
                RecruitPostDetailState(
                  loadFailure: RecruitPostFailureReason.postMissing,
                ) =>
                  _missing(),
                RecruitPostDetailState(loadFailure: _?) => ErrorView(
                  message: '공고를 불러오지 못했어요. 다시 시도해 주세요.',
                  actionLabel: '다시 시도',
                  onAction: () => ref
                      .read(recruitPostDetailProvider(recruitPostId!).notifier)
                      .reload(),
                ),
                _ => const LoadingView.detail(),
              },
            ),
      bottomNavigationBar: post == null
          ? null
          : _BottomBar(
              post: post,
              onOpenReceivedInquiries: widget.onOpenReceivedInquiries,
              onInquire:
                  post.acceptsInquiry && widget.onInquire != null && !_inquiring
                  ? () => _inquire(post)
                  : null,
              favoritePending:
                  state?.running == RecruitPostDetailCommand.favorite,
              onManage: () => _manage(post),
              onToggleFavorite: () => ref
                  .read(recruitPostDetailProvider(post.recruitPostId).notifier)
                  .toggleFavorite(),
            ),
    );
  }

  Future<void> _inquire(RecruitPostDetail post) async {
    if (_inquiring) return;
    setState(() => _inquiring = true);
    try {
      await widget.onInquire?.call(post);
    } finally {
      if (mounted) setState(() => _inquiring = false);
    }
  }

  Widget _missing() => ErrorView(
    message: _missingMessage,
    actionLabel: '이전 화면으로',
    onAction: widget.onBack,
  );

  void _onChange(
    RecruitPostDetailState? previous,
    RecruitPostDetailState next,
  ) {
    if (next.deleted && previous?.deleted != true) {
      widget.onBack();
      return;
    }
    final failure = next.failure;
    if (failure == null || previous?.failure == failure) return;
    final title = switch (failure.command) {
      RecruitPostDetailCommand.favorite => '찜하지 못했어요',
      RecruitPostDetailCommand.close ||
      RecruitPostDetailCommand.delete => '공고를 변경하지 못했어요',
    };
    final message = switch (failure.reason) {
      RecruitPostFailureReason.postMissing => '이미 삭제된 공고예요.',
      RecruitPostFailureReason.postClosed => '이미 마감된 공고예요.',
      RecruitPostFailureReason.forbidden => '주최 팀 대표자만 공고를 관리할 수 있어요.',
      _ => '잠시 후 다시 시도해 주세요.',
    };
    showAppDialog(
      context,
      title: title,
      message: message,
      confirmLabel: '확인',
    ).then((_) {
      if (mounted) {
        ref
            .read(recruitPostDetailProvider(widget.recruitPostId!).notifier)
            .acknowledge();
      }
    });
  }

  /// 공고 관리 시트 (Figma 1330:3818) → 수정 화면 또는 마감·삭제 확인 팝업 (1330:3882·1330:3897).
  /// 공연 페이지의 공고 관리와 같은 시트·문구를 쓴다.
  Future<void> _manage(RecruitPostDetail post) async {
    if (_managing) return;
    _managing = true;
    try {
      final choice = await showRecruitPostManageSheet(
        context,
        concertTitle: post.concert.title,
        closed: post.closed,
      );
      if (!mounted || choice == null) return;
      final viewModel = ref.read(
        recruitPostDetailProvider(post.recruitPostId).notifier,
      );
      switch (choice) {
        case RecruitPostManageChoice.edit:
          await widget.onEdit(post.concert.concertId, post.recruitPostId);
          if (mounted) await viewModel.refresh();
        case RecruitPostManageChoice.close:
          if (await showAppDialog(
            context,
            title: '모집을 마감할까요?',
            message: '마감해도 공고는 팀 모집 탭에 남아요.',
            cancelLabel: '취소',
            confirmLabel: '마감하기',
          )) {
            await viewModel.close();
          }
        case RecruitPostManageChoice.delete:
          if (await showAppDialog(
            context,
            title: '공고를 삭제할까요?',
            message: '삭제한 공고는 되돌릴 수 없어요.',
            cancelLabel: '취소',
            confirmLabel: '삭제하기',
            destructive: true,
          )) {
            await viewModel.delete();
          }
      }
    } finally {
      _managing = false;
    }
  }
}

/// 포스터부터 참여 밴드까지. 구역 사이는 Figma `Divider`.
class _Body extends ConsumerWidget {
  const _Body({required this.post, this.onOpenBand});

  final RecruitPostDetail post;
  final ValueChanged<int>? onOpenBand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(recruitPostTodayProvider)();
    return ListView(
      children: [
        _Poster(url: post.concert.posterImageUrl),
        _Summary(post: post, today: today),
        const AppSectionDivider(),
        _WantedTeams(post: post),
        const AppSectionDivider(),
        _ConcertInfo(post: post),
        const AppSectionDivider(),
        _Bands(teams: post.teams, onOpenBand: onOpenBand),
      ],
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.url});

  final String? url;

  static const _height = 180.0; // Figma: Image 높이

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return ZoomablePhoto(
      photos: [if (url != null) NetworkImage(url)],
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          color: context.colors.fillStrong,
          image: url == null
              ? null
              : DecorationImage(image: NetworkImage(url), fit: BoxFit.cover),
        ),
      ),
    );
  }
}

/// 구역 하나: 여백 위 20 · 옆 20 · 아래 24 (Figma Info·이런 팀을 찾아요·공연 정보·참여 밴드).
class _Section extends StatelessWidget {
  const _Section({required this.spacing, required this.children});

  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // 포스터와 구분선은 화면 끝까지 그리되 본문은 하단 버튼과 같은 좌우 여백을 쓴다.
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.x5,
          AppSpacing.x5,
          AppSpacing.x5,
          AppSpacing.x6,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: spacing,
          children: children,
        ),
      ),
    );
  }
}

/// 태그 · 제목 · 장르와 지역 · 모집 현황 카드 (Figma Info).
class _Summary extends StatelessWidget {
  const _Summary({required this.post, required this.today});

  final RecruitPostDetail post;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final daysLeft = daysUntilLocalDate(post.deadline, today);
    final subtitle = [
      if (post.concert.genres.isNotEmpty) post.concert.genres.join(', '),
      ?post.concert.region,
    ].join(' | ');
    final confirmed = post.confirmedTeamCount;
    final remaining = post.remainingTeamCount;
    // 공연 페이지 모집 현황 카드와 같은 문구 (ConcertRecruitmentOverview).
    final progress = post.closed
        ? '$confirmed팀 확정, 모집 마감'
        : remaining > 0
        ? '$confirmed팀 확정, $remaining팀 더 모집 중'
        : '$confirmed팀 확정';

    return _Section(
      spacing: AppSpacing.x2_5,
      children: [
        Row(
          spacing: AppSpacing.x1_5,
          children: [
            if (post.mine)
              const AppTag(
                label: '내 공고',
                style: AppTagStyle.filled,
                size: AppTagSize.medium,
              ),
            if (post.closed)
              const AppTag(label: '마감')
            else ...[
              const AppTag(label: '모집 중', size: AppTagSize.medium),
              if (daysLeft != null && daysLeft >= 0)
                AppTag(
                  label: daysLeft == 0 ? 'D-DAY' : 'D-$daysLeft',
                  style: AppTagStyle.outlined,
                  size: AppTagSize.medium,
                ),
            ],
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.x1,
          children: [
            Text(
              post.concert.title,
              style: textStyles.title1Bold.copyWith(color: colors.labelStrong),
            ),
            if (subtitle.isNotEmpty)
              Text(
                subtitle,
                style: textStyles.caption1Regular.copyWith(
                  color: colors.labelAlternative,
                ),
              ),
          ],
        ),
        SizedBox(
          width: double.infinity,
          child: ShowRecruitProgressCard(
            title: progress,
            teamImages: [
              for (final team in post.teams.take(confirmed))
                _imageOf(team.profileImageUrl),
              // 삭제된 밴드는 teams에서 빠지지만 확정 팀 수에는 센다.
              for (var i = post.teams.length; i < confirmed; i++) null,
            ],
            openSlots: post.closed ? 0 : remaining,
          ),
        ),
      ],
    );
  }
}

/// 이런 팀을 찾아요 · 원하는 연주 기간 · 공고 소개 (Figma 1957:11349).
class _WantedTeams extends StatelessWidget {
  const _WantedTeams({required this.post});

  final RecruitPostDetail post;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final labelStyle = textStyles.body1Medium.copyWith(
      color: colors.labelAlternative,
    );
    final careerLevel = post.careerLevel;

    // Figma는 누를 수 없는 Chip(선택 전 모양)을 쓴다. 눌러도 아무것도 하지 않는다.
    Widget chip(String label) =>
        AppChip(label: label, selected: false, onTap: null);

    return _Section(
      spacing: AppSpacing.x3,
      children: [
        _SectionTitle('이런 팀을 찾아요'),
        if (post.teamTypes.isNotEmpty)
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            children: [for (final type in post.teamTypes) chip(type.label)],
          ),
        if (careerLevel != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.x1_5,
            children: [
              Text('원하는 연주 기간', style: labelStyle),
              chip(careerLevel.label),
            ],
          ),
        if (post.description.trim().isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x1_5,
            children: [
              Text('공고 소개', style: labelStyle),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.fillNormal,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.x3_5),
                  child: Text(
                    post.description,
                    style: textStyles.body1Regular.copyWith(
                      color: colors.labelStrong,
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// 공연 정보: 날짜 · 시간 · 장소 · 대관비 (Figma 1957:11371).
class _ConcertInfo extends StatelessWidget {
  const _ConcertInfo({required this.post});

  final RecruitPostDetail post;

  /// Figma: 정해지지 않은 값.
  static const _undecided = '미정';

  @override
  Widget build(BuildContext context) {
    final concert = post.concert;
    final start = formatLocalTime(concert.startTime);
    final end = formatLocalTime(concert.endTime);
    final fee = concert.rentalFee;
    final perTeam = post.rentalFeePerTeam;

    return _Section(
      spacing: AppSpacing.x3,
      children: [
        _SectionTitle('공연 정보'),
        _InfoRow(
          label: '날짜',
          value: formatLocalDate(concert.performDate) ?? _undecided,
        ),
        _InfoRow(
          label: '시간',
          value: switch ((start, end)) {
            (final start?, final end?) => '$start ~ $end',
            (final start?, null) => start,
            _ => _undecided,
          },
        ),
        _InfoRow(
          label: '장소',
          value: concert.place ?? concert.address ?? _undecided,
          detail: concert.place == null ? null : concert.address,
        ),
        _InfoRow(
          label: '대관비',
          value: fee == null
              ? _undecided
              : perTeam == null
              ? '${_won(fee)}원'
              : '${_won(fee)}원 (팀당 약 ${_won(perTeam)}원)',
        ),
      ],
    );
  }

  /// 600000 → 600,000.
  static String _won(int value) => value.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (match) => '${match[1]},',
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.detail});

  static const _labelWidth = 44.0; // Figma: 날짜·시간·장소·대관비 칸 폭

  final String label;
  final String value;

  /// 값 아래 작은 회색 줄 (장소의 주소).
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final caption = textStyles.caption1Regular.copyWith(
      color: colors.labelAlternative,
    );
    final detail = this.detail;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x4,
      children: [
        SizedBox(
          width: _labelWidth,
          child: Text(label, style: caption),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.x0_5,
            children: [
              Text(
                value,
                style: textStyles.body1Regular.copyWith(
                  color: colors.labelStrong,
                ),
              ),
              if (detail != null) Text(detail, style: caption),
            ],
          ),
        ),
      ],
    );
  }
}

/// 참여 밴드 (Figma 1957:11391). 주최 팀에 `주최` 배지. 누르면 [onOpenBand]로 밴드 프로필을 연다.
class _Bands extends StatelessWidget {
  const _Bands({required this.teams, this.onOpenBand});

  final List<RecruitPostTeam> teams;
  final ValueChanged<int>? onOpenBand;

  @override
  Widget build(BuildContext context) {
    return _Section(
      spacing: AppSpacing.x3,
      children: [
        Row(
          spacing: AppSpacing.x2,
          children: [
            _SectionTitle('참여 밴드'),
            Flexible(
              child: Text(
                '밴드를 누르면 프로필을 볼 수 있어요.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.caption1Regular.copyWith(
                  color: context.colors.labelAlternative,
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.x4,
          runSpacing: AppSpacing.x4,
          children: [
            for (final team in teams)
              Semantics(
                button: onOpenBand != null,
                label: '${team.name} 밴드 프로필',
                child: InkWell(
                  key: ValueKey('recruitPostDetail_band_${team.bandId}'),
                  onTap: switch (onOpenBand) {
                    final open? => () => open(team.bandId),
                    null => null,
                  },
                  child: ShowTeamAvatar(
                    name: team.name,
                    image: _imageOf(team.profileImageUrl),
                    hostLabel: team.host ? '주최' : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: context.textStyles.title2Bold.copyWith(
        color: context.colors.labelStrong,
      ),
    );
  }
}

/// 아래 고정 버튼 줄 (Figma BottomBar). 위 테두리 + 버튼 두 개.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.post,
    required this.favoritePending,
    required this.onInquire,
    required this.onOpenReceivedInquiries,
    required this.onManage,
    required this.onToggleFavorite,
  });

  final RecruitPostDetail post;
  final bool favoritePending;
  final VoidCallback? onInquire;
  final VoidCallback? onOpenReceivedInquiries;
  final VoidCallback onManage;
  final VoidCallback onToggleFavorite;

  static const _favoriteWidth = 62.0; // Figma: 찜 버튼 폭

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final List<Widget> actions = post.mine
        ? [
            // Figma 폭 112는 버튼 옆 여백 30을 빼면 글자가 잘려 글자 폭에 맞춘다.
            AppButton(
              key: RecruitPostDetailView.manageKey,
              label: '공고 관리',
              variant: AppButtonVariant.weak,
              onPressed: onManage,
            ),
            Expanded(
              child: AppButton(
                key: RecruitPostDetailView.inquiriesKey,
                label: '받은 문의 전체 보기',
                onPressed: onOpenReceivedInquiries,
              ),
            ),
          ]
        : [
            _FavoriteButton(
              favorite: post.favorite,
              onPressed: favoritePending ? null : onToggleFavorite,
            ),
            Expanded(
              child: AppButton(
                key: RecruitPostDetailView.inquireKey,
                label: post.closed ? '모집 마감된 공고예요' : '문의하기',
                onPressed: onInquire,
              ),
            ),
          ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundNormal,
        border: Border(top: BorderSide(color: colors.lineNeutral)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: AppSpacing.x4),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x4,
            AppSpacing.x5,
            0,
          ),
          child: Row(spacing: AppSpacing.x3, children: actions),
        ),
      ),
    );
  }
}

/// 찜 버튼 (Figma Btn Weak XL + IconBookmark). 꺼짐은 선 아이콘, 켜짐은 채운 아이콘.
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.favorite, required this.onPressed});

  final bool favorite;
  final VoidCallback? onPressed;

  static const _height = 52.0; // Figma: Btn XL 높이
  static const _iconSize = 20.0; // Figma: IconBookmark

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // 자식 InkWell의 읽기를 숨기는 대신 이름·상태·탭 동작을 여기서 알린다 (화면 읽기 도구로도 누를 수 있게).
    // 요청 중([onPressed] null)에는 비활성이라 접근성 탭도 막힌다.
    return Semantics(
      button: true,
      enabled: onPressed != null,
      selected: favorite,
      label: favorite ? '찜 해제' : '찜하기',
      onTap: onPressed,
      excludeSemantics: true,
      child: SizedBox(
        width: _BottomBar._favoriteWidth,
        height: _height,
        child: Material(
          color: colors.backgroundNormal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: colors.lineNeutral),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: RecruitPostDetailView.favoriteKey,
            onTap: onPressed,
            child: Center(
              child: AppIcon(
                favorite ? AppIcons.bookmark : AppIcons.bookmarkLine,
                size: _iconSize,
                color: colors.labelNormal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

ImageProvider? _imageOf(String? url) => url == null ? null : NetworkImage(url);
