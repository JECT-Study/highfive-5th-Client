import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tab_list.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/recruit_post_manage_sheet.dart';
import '../../../recruitments/models/recruit_post_failure.dart';
import '../../models/concert_access.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_status.dart';
import '../../models/recruitment_status.dart';
import '../providers/concert_creation_providers.dart';
import '../providers/concert_detail_providers.dart';
import '../providers/concert_management_providers.dart';
import '../providers/concert_participants_providers.dart';
import '../view_models/concert_recruit_post_view_model.dart';
import '../widgets/concert_created_dialog.dart';
import '../widgets/concert_info_tab.dart';
import '../widgets/concert_page_header.dart';
import '../widgets/concert_management_feedback.dart';
import '../widgets/concert_management_popup.dart';
import '../widgets/recruit_post_load_sheet.dart';

/// 합동공연 페이지 안의 탭. 경로를 나누지 않고 화면 상태로 둔다 (docs/mobile-architecture.md 11절).
enum ConcertPageTab {
  info('정보'),
  feed('피드'),
  schedule('일정'),
  tickets('티켓 관리');

  const ConcertPageTab(this.label);

  final String label;
}

/// 합동공연 페이지 (`/shows/:showId`, Figma `정보탭_*` 2217:122759·2217:122814).
///
/// 참여 팀 멤버만 본다. 서버는 참여자가 아니면 403 `AUTH_005`로 막고, 화면은 응답의 `myBandIds`가 비어도
/// 참여자가 아닌 것으로 본다. 없는 공연(404 `CONCERT_001`)과 참여자가 아닌 경우는 명세대로 안내한 뒤
/// 이전 화면으로 돌아가게 하고, 그 밖의 오류는 다시 시도를 보인다.
class ConcertDetailView extends ConsumerStatefulWidget {
  const ConcertDetailView({
    super.key,
    required this.concertId,
    this.takeCreation,
    this.nativeAppKey,
    required this.onBack,
    required this.onEdit,
    this.onDeleted,
    this.onBandTap,
    this.chatAction,
    this.onCreateRecruitPost,
    this.onEditRecruitPost,
    this.onViewRecruitPost,
    this.onOpenReceivedInquiries,
    this.feedTabBuilder,
    this.onWriteFeedPost,
    this.scheduleTabBuilder,
    this.onAddSchedule,
    this.ticketTabBuilder,
    this.ticketOverviewBuilder,
    this.onRefreshOverview,
    this.initialTab = ConcertPageTab.info,
    this.clock,
  });

  /// 주소의 공연 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 없는 공연 안내를 보인다.
  final int? concertId;

  /// 생성으로 열린 상세에서만 최초 진입 시 한 번 소비한다.
  final bool Function()? takeCreation;

  final String? nativeAppKey;
  final VoidCallback onBack;
  final VoidCallback? onDeleted;

  /// 공연 정보 수정 화면으로 간다. 라우트 표에 수정 화면이 없으면 null이고, 정보 수정 버튼은 비활성이다.
  final VoidCallback? onEdit;

  /// 선택한 팀의 셋리스트를 열고 닫힐 때 끝난다.
  final Future<void> Function(int bandId)? onBandTap;

  /// 참여 권한이 확인된 공연 페이지에만 표시하는 채팅 바로가기.
  final Widget? chatAction;

  /// 모집 공고 작성 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다. 라우트 표에 작성 화면이 없으면 null이고,
  /// 정보 탭에 "모집 공고 올리기" 카드를 보이지 않는다.
  final Future<void> Function()? onCreateRecruitPost;

  /// 공고 수정 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다. null이면 공고 관리 시트의 수정을 누를 수 없다.
  final Future<void> Function(int recruitPostId)? onEditRecruitPost;

  /// 공고 상세 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다. null이면 공고 보기 버튼을 보이지 않는다.
  final Future<void> Function(int recruitPostId)? onViewRecruitPost;
  final VoidCallback? onOpenReceivedInquiries;

  /// 피드 탭 내용(sliver). 피드 기능이 채운다 (공연 기능은 피드를 import하지 않는다).
  /// null이면 "피드는 준비 중이에요"를 보인다.
  final Widget Function(ConcertDetail concert)? feedTabBuilder;

  /// 피드 글쓰기 화면을 연다. null이면 피드 탭에 글쓰기 버튼을 보이지 않는다.
  final VoidCallback? onWriteFeedPost;

  /// 일정 탭 내용(sliver). 일정 기능이 채운다 (공연 기능은 일정을 import하지 않는다).
  /// null이면 "일정은 준비 중이에요"를 보인다.
  final Widget Function(ConcertDetail concert)? scheduleTabBuilder;

  /// 일정 등록 화면을 연다. null이면 일정 탭에 일정 등록 버튼을 보이지 않는다.
  final VoidCallback? onAddSchedule;

  /// 현재 공연의 티켓 관리 화면. 예시 공연에는 실제 티켓 요청을 연결하지 않는다.
  final Widget Function(ConcertDetail concert)? ticketTabBuilder;

  /// 판매가 시작된 공연의 정보 탭 카드. 명단·계좌 정보는 요청하지 않는다.
  final Widget Function(ConcertDetail concert)? ticketOverviewBuilder;
  final RefreshCallback? onRefreshOverview;

  /// 홈의 티켓 관리 바로가기에서 들어오면 티켓 탭을 먼저 연다.
  final ConcertPageTab initialTab;

  /// 지금 시각(D-day 기준). 없으면 기기 시각이다. 테스트·골든에서 날짜를 정할 때만 넘긴다.
  final DateTime Function()? clock;

  static const forbiddenKey = ValueKey('concertDetail_forbidden');
  static const notFoundKey = ValueKey('concertDetail_notFound');
  static const failureKey = ValueKey('concertDetail_failure');
  static const writeFeedPostKey = ValueKey('concertDetail_writeFeedPost');
  static const addScheduleKey = ValueKey('concertDetail_addSchedule');

  @override
  ConsumerState<ConcertDetailView> createState() => _ConcertDetailViewState();
}

class _ConcertDetailViewState extends ConsumerState<ConcertDetailView> {
  late var _tab = widget.initialTab;
  late bool _awaitingCreation;

  @override
  void initState() {
    super.initState();
    _awaitingCreation = widget.takeCreation?.call() ?? false;
  }

  @override
  void didUpdateWidget(ConcertDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.concertId != widget.concertId ||
        widget.takeCreation == null) {
      _awaitingCreation = false;
    }
  }

  /// 다시 시도로 보낸 요청의 결과를 기다리는 중. 자동 재시도 대기와 상태 값이 같아 화면이 따로 기억한다.
  var _retrying = false;

  /// 불러오기 시트나 작성 화면이 열려 있다. 연타로 두 번 열지 않는다.
  var _openingRecruitPost = false;
  var _openingSetlist = false;

  Future<void> _openSetlist(ConcertDetail concert, int bandId) async {
    if (!mounted) return;
    final id = widget.concertId;
    final open = widget.onBandTap;
    if (id == null ||
        open == null ||
        _openingSetlist ||
        _tab != ConcertPageTab.info ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final detail = ref.read(concertDetailProvider(id));
    final participants = ref.read(concertParticipantsProvider(id));
    if (detail.isLoading ||
        detail.hasError ||
        !identical(detail.asData?.value, concert) ||
        detail.asData?.value.myBandIds.isNotEmpty != true ||
        participants.isLoading ||
        participants.hasError ||
        participants.asData?.value.teams.any((team) => team.bandId == bandId) !=
            true) {
      return;
    }
    final detailOwner = ref.read(concertRepositoryProvider);
    final participantsOwner = ref.read(concertParticipantsRepositoryProvider);
    _openingSetlist = true;
    try {
      await open(bandId);
      if (mounted &&
          widget.concertId == id &&
          _tab == ConcertPageTab.info &&
          ModalRoute.of(context)?.isCurrent == true &&
          identical(ref.read(concertRepositoryProvider), detailOwner) &&
          identical(
            ref.read(concertParticipantsRepositoryProvider),
            participantsOwner,
          )) {
        final currentDetail = ref.read(concertDetailProvider(id));
        if (!currentDetail.hasError &&
            currentDetail.asData?.value.myBandIds.isNotEmpty == true) {
          final currentParticipants = ref.read(concertParticipantsProvider(id));
          if (!_isForbidden(currentParticipants.error) &&
              !_isNotFound(currentParticipants.error)) {
            ref.invalidate(concertParticipantsProvider(id));
          }
        }
      }
    } finally {
      _openingSetlist = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final concertId = widget.concertId;
    if (concertId == null) return _scaffold(_notFound());
    return ConcertManagementFeedback(
      key: ValueKey(concertId),
      concertId: concertId,
      onDeleted: widget.onDeleted ?? widget.onBack,
      onUnavailable: widget.onBack,
      child: _body(concertId),
    );
  }

  Widget _scaffold(Widget body, {Widget? chatAction}) => Scaffold(
    appBar: AppTopBar(
      title: '합동 공연',
      trailing: chatAction,
      leading: AppIconButton(
        icon: const AppIcon(AppIcons.arrowBack),
        tooltip: '뒤로',
        onPressed: widget.onBack,
      ),
    ),
    // Figma 1372:5818 오른쪽 아래 "일정 등록". 일정 탭에서만 보인다.
    floatingActionButton: switch (_tab) {
      // Figma 1372:9547 오른쪽 아래 "글쓰기". 피드 탭에서만 보인다.
      ConcertPageTab.feed when widget.onWriteFeedPost != null => AppButton(
        key: ConcertDetailView.writeFeedPostKey,
        label: '글쓰기',
        size: AppButtonSize.floating,
        icon: const AppIcon(AppIcons.add),
        onPressed: widget.onWriteFeedPost,
      ),
      ConcertPageTab.schedule when widget.onAddSchedule != null => AppButton(
        key: ConcertDetailView.addScheduleKey,
        label: '일정 등록',
        size: AppButtonSize.floating,
        icon: const AppIcon(AppIcons.add),
        onPressed: widget.onAddSchedule,
      ),
      _ => null,
    },
    // 공연 요약, 탭과 탭 본문이 스크롤 위치와 관계없이 같은 너비를 쓴다.
    body: SafeArea(top: false, child: body),
  );

  Widget _body(int concertId) {
    final detailProvider = concertDetailProvider(concertId);
    if (_awaitingCreation) _checkCreation(concertId);
    ref.listen(detailProvider, (_, next) {
      if (_retrying && (!next.isLoading || next.retrying)) {
        setState(() => _retrying = false);
      }
    });
    ref.listen(concertRecruitPostProvider(concertId), (previous, next) {
      if (previous?.failure == null && next.failure != null) {
        _recruitPostResult(next, concertId);
      }
    });
    // 직접 갱신하는 동안에는 직전 데이터를 유지한다. 저장소가 바뀌어 다시
    // 불러오는 중이거나 오류가 발생하면 이전 세션의 내용을 표시하지 않는다.
    final detail = ref.watch(
      detailProvider.select(
        (state) => (concert: state.asData?.value, error: state.error),
      ),
    );
    // 없는 공연·참여하지 않은 공연은 이전 값이 있어도 더 보여 주지 않는다 (삭제·빼기 뒤 다시 불러온 경우).
    if (_isForbidden(detail.error)) return _scaffold(_forbidden());
    if (_isNotFound(detail.error)) return _scaffold(_notFound());
    if (detail.error != null) {
      // 자동 재시도를 기다리는 동안과 갱신이 실패한 뒤에도 이전 값 대신 실패를 알리고 다시 시도하게 한다.
      return _scaffold(
        ErrorView(
          key: ConcertDetailView.failureKey,
          message: '공연 정보를 불러오지 못했어요. 다시 시도해 주세요.',
          actionLabel: '다시 시도',
          loading: _retrying,
          onAction: () {
            setState(() => _retrying = true);
            ref.invalidate(detailProvider);
          },
        ),
      );
    }
    final concert = detail.concert;
    if (concert == null) {
      return _scaffold(const LoadingView.detail());
    }
    if (concert.myBandIds.isEmpty) return _scaffold(_forbidden());
    // 참여 밴드 조회도 같은 접근 규칙(참여 팀 멤버)을 따른다. 403·404면 이전 목록이 있어도 내용을 막는다.
    // 명단 자체는 참여 밴드 영역만 구독한다. 갱신 때 상단과 지도를 다시 만들지 않는다.
    final access = ref.watch(
      concertParticipantsProvider(concertId).select(
        (state) => (
          forbidden: _isForbidden(state.error),
          notFound: _isNotFound(state.error),
        ),
      ),
    );
    if (access.forbidden) return _scaffold(_forbidden());
    if (access.notFound) return _scaffold(_notFound());
    return _scaffold(_page(concert), chatAction: widget.chatAction);
  }

  /// 첫 상세와 참여 밴드 조회가 모두 끝난 정보 탭에서만 제안한다.
  /// 오류나 이탈 뒤의 재시도·복귀는 새로운 생성이 아니다.
  void _checkCreation(int id) {
    final detail = ref.watch(concertDetailProvider(id));
    if (_tab != ConcertPageTab.info ||
        ModalRoute.isCurrentOf(context) != true ||
        widget.onCreateRecruitPost == null ||
        ref.watch(concertCreationSessionProvider) == null ||
        detail.hasError) {
      _awaitingCreation = false;
      return;
    }
    if (detail.isLoading && !detail.hasValue) return;
    final concert = detail.asData?.value;
    if (!detail.isLoading &&
        concert != null &&
        concert.concertId == id &&
        concert.status == ConcertStatus.preparing &&
        ConcertAccess(concert).canManage &&
        concert.recruitment == null) {
      final roster = ref.watch(concertParticipantsProvider(id));
      if (roster.isLoading && !roster.hasValue && !roster.hasError) return;
      if (!roster.isLoading && !roster.hasError) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _startRecruitPost(concert, fromCreation: true);
        });
      }
    }
    _awaitingCreation = false;
  }

  /// 공연 정보 불러오기 시트를 거쳐 공고 작성 또는 공연 정보 수정으로 간다 (Figma 1372:4560).
  /// 수정을 고르면 수정 후 공연 페이지로 돌아오고, 다시 "모집 공고 올리기"를 눌러야 작성한다.
  Future<void> _startRecruitPost(
    ConcertDetail concert, {
    bool fromCreation = false,
  }) async {
    if (_openingRecruitPost) return;
    final id = concert.concertId;
    final session = ref.read(concertCreationSessionProvider);
    final owner = ref.read(concertManagementRepositoryProvider);
    bool current() {
      if (!mounted ||
          widget.concertId != id ||
          _tab != ConcertPageTab.info ||
          ModalRoute.of(context)?.isCurrent != true ||
          !owner.active ||
          !identical(owner, ref.read(concertManagementRepositoryProvider)) ||
          !identical(session, ref.read(concertCreationSessionProvider))) {
        return false;
      }
      final detail = ref.read(concertDetailProvider(id));
      final roster = ref.read(concertParticipantsProvider(id));
      // select는 같은 값의 재조회에서 기존 카드와 콜백을 유지한다.
      return !detail.isLoading &&
          !detail.hasError &&
          detail.asData?.value == concert &&
          !_isForbidden(roster.error) &&
          !_isNotFound(roster.error) &&
          (!fromCreation ||
              (session != null && !roster.isLoading && !roster.hasError));
    }

    if (!current()) return;
    _openingRecruitPost = true;
    try {
      if (fromCreation) {
        final recruit = await showConcertManagementPopup(
          context,
          ref,
          ConcertCreatedDialog(concert: concert),
        );
        if (!recruit || !current()) return;
      }
      if (!mounted) return;
      final choice = await showRecruitPostLoadSheet(
        context,
        concert: concert,
        canShow: (sheet) {
          final detail = sheet.watch(concertDetailProvider(id));
          final roster = sheet.watch(concertParticipantsProvider(id));
          return mounted &&
              widget.concertId == id &&
              owner.active &&
              identical(
                owner,
                sheet.watch(concertManagementRepositoryProvider),
              ) &&
              identical(session, sheet.watch(concertCreationSessionProvider)) &&
              !detail.isLoading &&
              !detail.hasError &&
              detail.asData?.value == concert &&
              !_isForbidden(roster.error) &&
              !_isNotFound(roster.error);
        },
      );
      if (!current()) return;
      switch (choice) {
        case RecruitPostLoadChoice.load:
          await widget.onCreateRecruitPost?.call();
          // 작성 화면에서 공고를 올렸거나 이미 있던 공고를 만났을 수 있다. 모집 현황을 다시 읽는다.
          if (mounted &&
              widget.concertId == id &&
              owner.active &&
              identical(owner, ref.read(concertManagementRepositoryProvider))) {
            ref.invalidate(concertDetailProvider(id));
          }
        case RecruitPostLoadChoice.edit:
          widget.onEdit?.call();
        case null:
          break;
      }
    } finally {
      _openingRecruitPost = false;
    }
  }

  /// 공고 관리 시트 (Figma 1330:3818) → 수정 화면 또는 마감·삭제 확인 팝업 (1330:3882·1330:3897).
  Future<void> _manageRecruitPost(
    ConcertDetail concert,
    ConcertRecruitment recruitment,
  ) async {
    if (_openingRecruitPost) return;
    _openingRecruitPost = true;
    try {
      final choice = await showRecruitPostManageSheet(
        context,
        concertTitle: concert.title,
        closed: recruitment.status == RecruitmentStatus.closed,
      );
      if (!mounted || choice == null) return;
      final viewModel = ref.read(
        concertRecruitPostProvider(concert.concertId).notifier,
      );
      switch (choice) {
        case RecruitPostManageChoice.edit:
          final edit = widget.onEditRecruitPost;
          if (edit == null) return;
          await edit(recruitment.recruitPostId);
          if (mounted) ref.invalidate(concertDetailProvider(concert.concertId));
        case RecruitPostManageChoice.close:
          if (await showAppDialog(
            context,
            title: '모집을 마감할까요?',
            message: '마감해도 공고는 팀 모집 탭에 남아요.',
            cancelLabel: '취소',
            confirmLabel: '마감하기',
          )) {
            await viewModel.close(recruitment.recruitPostId);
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
            await viewModel.delete(recruitment.recruitPostId);
          }
      }
    } finally {
      _openingRecruitPost = false;
    }
  }

  /// 마감·삭제 결과 안내. 성공하면 모집 현황 카드가 바뀌므로 실패만 알린다.
  void _recruitPostResult(ConcertRecruitPostState state, int concertId) {
    final failure = state.failure;
    if (failure == null) return;
    final message = switch (failure) {
      RecruitPostFailureReason.postMissing => '이미 삭제된 공고예요.',
      RecruitPostFailureReason.postClosed => '이미 마감된 공고예요.',
      RecruitPostFailureReason.forbidden => '주최 팀 대표자만 공고를 관리할 수 있어요.',
      _ => '잠시 후 다시 시도해 주세요.',
    };
    showAppDialog(
      context,
      title: '공고를 변경하지 못했어요',
      message: message,
      confirmLabel: '확인',
    ).then((_) {
      if (mounted) {
        ref.read(concertRecruitPostProvider(concertId).notifier).acknowledge();
      }
    });
  }

  Widget _forbidden() => ErrorView(
    key: ConcertDetailView.forbiddenKey,
    message: '이 공연에 참여한 팀만 볼 수 있어요.',
    actionLabel: '이전 화면으로',
    onAction: widget.onBack,
  );

  Widget _notFound() => ErrorView(
    key: ConcertDetailView.notFoundKey,
    message: '공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.',
    actionLabel: '이전 화면으로',
    onAction: widget.onBack,
  );

  Widget _page(ConcertDetail concert) {
    final tabs = [
      for (final tab in ConcertPageTab.values)
        if (tab != ConcertPageTab.tickets || widget.ticketTabBuilder != null)
          tab,
    ];
    final selected = tabs.contains(_tab) ? _tab : ConcertPageTab.info;
    final hasTicketPage = const {
      ConcertStatus.selling,
      ConcertStatus.salePaused,
      ConcertStatus.saleClosed,
    }.contains(concert.status);
    return RefreshIndicator.adaptive(
      notificationPredicate: (notification) =>
          selected == ConcertPageTab.info &&
          defaultScrollNotificationPredicate(notification) &&
          notification.metrics.axis == Axis.vertical,
      onRefresh: () => _refreshInfo(concert.concertId, hasTicketPage),
      child: CustomScrollView(
        physics: selected == ConcertPageTab.info
            ? const AlwaysScrollableScrollPhysics()
            : null,
        slivers: [
          SliverPadding(
            // Figma: 상단 바와 머리 사이 10, 머리와 탭 사이 14, 좌우 20.
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x2_5,
              AppSpacing.x5,
              AppSpacing.x3_5,
            ),
            sliver: SliverToBoxAdapter(
              child: ConcertPageHeader(
                detail: concert,
                onEdit: widget.onEdit,
                clock: widget.clock,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: AppTabList(
              style: hasTicketPage
                  ? AppTabListStyle.subtle
                  : AppTabListStyle.standard,
              labels: [for (final tab in tabs) tab.label],
              selectedIndex: tabs.indexOf(selected),
              onSelected: (index) => setState(() => _tab = tabs[index]),
            ),
          ),
          // 탭 왕복 중에도 진행 중인 재시도의 비활성 상태를 보존한다.
          SliverVisibility(
            visible: selected == ConcertPageTab.info,
            maintainState: true,
            sliver: Builder(
              builder: (context) {
                final info = ConcertInfoTab(
                  sectioned: true,
                  detail: concert,
                  ticketOverview:
                      selected == ConcertPageTab.info && hasTicketPage
                      ? widget.ticketOverviewBuilder?.call(concert)
                      : null,
                  nativeAppKey: widget.nativeAppKey,
                  onBandTap: widget.onBandTap == null
                      ? null
                      : (bandId) => _openSetlist(concert, bandId),
                  onOpenReceivedInquiries: widget.onOpenReceivedInquiries,
                  onStartRecruitPost: widget.onCreateRecruitPost == null
                      ? null
                      : () => _startRecruitPost(concert),
                  onManageRecruitPost: switch (concert.recruitment) {
                    final recruitment? => () => _manageRecruitPost(
                      concert,
                      recruitment,
                    ),
                    null => null,
                  },
                  onViewRecruitPost: switch ((
                    concert.recruitment,
                    widget.onViewRecruitPost,
                  )) {
                    (final recruitment?, final view?) => () async {
                      await view(recruitment.recruitPostId);
                      // 상세에서 마감·삭제했을 수 있어 모집 현황을 다시 읽는다.
                      if (mounted) {
                        ref.invalidate(
                          concertDetailProvider(concert.concertId),
                        );
                      }
                    },
                    _ => null,
                  },
                );
                return info.buildSlivers(context);
              },
            ),
          ),
          // 피드·일정 탭의 내용은 피드·일정 기능(리자 담당)이 채운다.
          if (selected == ConcertPageTab.feed)
            widget.feedTabBuilder?.call(concert) ??
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(message: '피드는 준비 중이에요'),
                ),
          if (selected == ConcertPageTab.tickets)
            SliverToBoxAdapter(child: widget.ticketTabBuilder?.call(concert)),
          if (selected == ConcertPageTab.schedule)
            widget.scheduleTabBuilder?.call(concert) ??
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(message: '일정은 준비 중이에요'),
                ),
        ],
      ),
    );
  }

  Future<void> _refreshInfo(int id, bool hasTicketPage) async {
    final detail = concertDetailProvider(id);
    final participants = concertParticipantsProvider(id);
    // 조회 오류와 권한 변경은 각 구독부에서 처리하고, 로딩 중인 요청은 재사용한다.
    await Future.wait<Object?>([
      AsyncValue.guard(
        () => ref.read(detail).isLoading
            ? ref.read(detail.future)
            : ref.refresh(detail.future),
      ),
      AsyncValue.guard(
        () => ref.read(participants).isLoading
            ? ref.read(participants.future)
            : ref.refresh(participants.future),
      ),
      if (hasTicketPage &&
          widget.ticketOverviewBuilder != null &&
          widget.onRefreshOverview != null)
        AsyncValue.guard(widget.onRefreshOverview!),
    ]);
  }
}

/// 명세의 참여 권한 오류 그대로만 본다. 다른 403은 일반 실패(다시 시도)로 둔다.
bool _isForbidden(Object? error) =>
    error is ApiException &&
    error.statusCode == 403 &&
    error.code == 'AUTH_005';

/// 명세의 공연 없음 오류 그대로만 본다. 코드 없는 404(게이트웨이 등)는 일반 실패로 둔다.
bool _isNotFound(Object? error) =>
    error is ApiException &&
    error.statusCode == 404 &&
    error.code == 'CONCERT_001';
