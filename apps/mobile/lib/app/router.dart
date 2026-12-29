import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/account/presentation/views/withdrawal_row.dart';
import '../features/auth/models/next_step.dart';
import '../features/auth/models/session.dart';
import '../features/auth/presentation/providers/profile_providers.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/auth/presentation/views/login_view.dart';
import '../features/auth/presentation/views/profile_info_view.dart';
import '../features/auth/presentation/views/profile_photo_view.dart';
import '../features/auth/presentation/views/splash_view.dart';
import '../features/auth/presentation/views/term_document_view.dart';
import '../features/auth/presentation/views/terms_detail_view.dart';
import '../features/auth/presentation/widgets/my_profile_section.dart';
import '../features/bands/presentation/providers/band_profile_providers.dart';
import '../features/bands/presentation/views/band_basics_view.dart';
import '../features/bands/presentation/views/band_details_view.dart';
import '../features/bands/presentation/views/band_edit_view.dart';
import '../features/bands/presentation/views/band_invite_view.dart';
import '../features/bands/presentation/views/band_photo_view.dart';
import '../features/bands/presentation/views/band_profile_view.dart';
import '../features/bands/presentation/views/band_start_view.dart';
import '../features/bands/presentation/widgets/band_profile_content.dart';
import '../features/bands/presentation/widgets/my_bands_section.dart';
import '../features/chat/models/chat_inbox_item.dart';
import '../features/chat/models/chat_room.dart';
import '../features/chat/presentation/providers/chat_providers.dart';
import '../features/chat/presentation/views/chat_list_view.dart';
import '../features/chat/presentation/views/concert_chat_room_view.dart';
import '../features/chat/presentation/views/inquiry_chat_view.dart';
import '../features/dev_gallery/presentation/views/widget_gallery_view.dart';
import '../features/entry/presentation/views/live_concert_entry_view.dart';
import '../features/entry/presentation/widgets/ended_entry_summary.dart';
import '../features/entry/presentation/views/entry_demo_view.dart';
import '../features/home/presentation/view_models/home_recruiting_view_model.dart';
import '../features/home/presentation/views/home_view.dart';
import '../features/home/presentation/widgets/home_recruiting_section.dart';
import '../features/lineup/presentation/providers/lineup_providers.dart';
import '../features/lineup/presentation/views/lineup_view.dart';
import '../features/lineup/presentation/views/setlist_view.dart';
import '../features/my_page/presentation/views/my_page_view.dart';
import '../features/my_page/presentation/views/contact_view.dart';
import '../features/my_page/presentation/views/settings_view.dart';
import '../features/notifications/models/app_notification.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import '../features/notifications/presentation/view_models/notification_permission_view_model.dart';
import '../features/notifications/presentation/views/notification_list_view.dart';
import '../features/notifications/presentation/views/notification_permission_prompt.dart';
import '../features/notifications/presentation/views/notification_settings_section.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';
import '../features/performances/data/repositories/host_band_repository.dart';
import '../features/performances/models/concert_access.dart';
import '../features/performances/models/concert_edit_form.dart';
import '../features/performances/models/concert_genre_label.dart';
import '../features/performances/models/concert_detail.dart';
import '../features/performances/models/concert_status.dart';
import '../features/performances/models/concert_venue.dart';
import '../features/performances/models/host_band.dart';
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../features/performances/presentation/providers/concert_detail_providers.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../features/performances/presentation/view_models/my_concerts_view_model.dart';
import '../features/feeds/presentation/views/feed_notice_list_view.dart';
import '../features/feeds/presentation/views/feed_post_detail_view.dart';
import '../features/feeds/presentation/views/feed_post_write_view.dart';
import '../features/feeds/presentation/widgets/feed_tab.dart';
import '../features/performances/presentation/views/concert_band_profile_view.dart';
import '../features/performances/presentation/views/concert_detail_view.dart';
import '../features/schedules/presentation/views/schedule_detail_view.dart';
import '../features/schedules/presentation/views/schedule_write_view.dart';
import '../features/schedules/presentation/widgets/schedule_tab.dart';
import '../features/performances/presentation/views/concert_edit_view.dart';
import '../features/performances/presentation/views/concert_venue_map_preview.dart';
import '../features/performances/presentation/views/concert_venue_confirmation_view.dart';
import '../features/performances/presentation/views/concert_venue_search_view.dart';
import '../features/performances/presentation/views/my_concerts_section.dart';
import '../features/performances/presentation/widgets/concert_venue_map.dart';
import '../features/recruitments/presentation/providers/recruit_post_providers.dart';
import '../features/recruitments/presentation/views/recruit_post_create_view.dart';
import '../features/recruitments/presentation/views/recruit_post_edit_view.dart';
import '../features/recruitments/presentation/views/recruit_search_view.dart';
import '../features/recruitments/presentation/views/recruitment_list_view.dart';
import '../features/recruitments/presentation/widgets/recruit_favorite_list_body.dart';
import '../features/ticketing/models/ticket_preview_concert.dart';
import '../features/ticketing/presentation/providers/ticket_page_providers.dart';
import '../features/ticketing/presentation/providers/ticket_settings_providers.dart';
import '../features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';
import '../features/ticketing/presentation/view_models/live_ticket_sales_view_model.dart';
import '../features/ticketing/presentation/views/concert_ticket_tab.dart';
import '../features/ticketing/presentation/views/ticket_management_preview.dart';
import '../shared/theme/app_colors.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/show/show_meta_text.dart';
import 'analytics_consent_row.dart';
import 'band_profile_inquiry_button.dart';
import 'chat_composition.dart';
import 'concert_chat_entry.dart';
import 'concert_creation_entry.dart';
import 'schedule_place_composition.dart';
import 'dev_home_demo.dart';
import 'dev_mock_concert_session.dart';
import 'env.dart';
import 'lineup_route_scope.dart';
import 'live_home_band_section.dart';
import 'live_home_operations_section.dart';
import 'main_shell.dart';
import 'providers.dart';
import 'recruit_inquiry_composition.dart';
import 'routes.dart';
import 'ticket_booking_redirect.dart';

/// 로그인 전에만 머무는 화면. 로그인 상태면 홈으로 보낸다.
const _signedOutRoutes = {AppRoutes.login, AppRoutes.signup};

/// 약관 상세(`/terms/:termId`). 약관 동의 전에만 연다.
bool _isTermsDetail(String location) =>
    location.startsWith('${AppRoutes.terms}/');

/// 온보딩 개인 프로필 두 화면. 프로필을 만들기 전(`nextStep` profile)과,
/// 밴드 시작에서 "이전"으로 저장한 프로필을 고칠 때(`nextStep` bandStart) 연다.
const _profileRoutes = {
  AppRoutes.onboardingProfile,
  AppRoutes.onboardingProfilePhoto,
};

/// 온보딩 밴드 시작 화면들. 속한 밴드가 없을 때(`nextStep` bandStart)만 연다.
/// 코드로 합류하기(`onboardingBandJoin`)는 그 화면을 만들 때 추가한다.
const _bandStartRoutes = {
  AppRoutes.onboardingBand,
  AppRoutes.onboardingBandNew,
  AppRoutes.onboardingBandNewDetails,
  AppRoutes.onboardingBandNewPhoto,
};

// Riverpod가 로딩·오류에 보관한 이전 계정은 경로와 캐시의 소유자가 아니다.
Session? _activeSession(AsyncValue<Session?>? state) =>
    state == null || state.isLoading || state.hasError ? null : state.value;

/// 세션 상태에 맞는 경로. 그대로 두면 null.
///
/// - 세션을 읽는 중 → 스플래시
/// - 로그인 안 됨(복원 실패 포함) → 로그인 전 화면만, 나머지는 로그인으로
/// - 로그인 됨 + [holdOnLogin](알림 허용 팝업에 아직 답하지 않음) + 로그인 화면 → 그대로 머문다
/// - 로그인 됨 + 약관 동의 전(`nextStep` terms) → 로그인 화면에 머문다. 약관 동의 시트는 로그인 화면이 띄우고,
///   약관 상세는 그 위에 쌓인다. 나머지는 로그인으로
/// - 로그인 됨 + 프로필 만들기 전(`nextStep` profile) → 프로필 정보·사진 화면만, 나머지는 프로필 정보로
/// - 로그인 됨 + 속한 밴드가 없음(`nextStep` bandStart) → 밴드 시작·새 밴드·프로필 고치기 화면만, 나머지는 밴드 시작으로
///   (프로필을 저장하면 사진 화면이 밴드 시작으로 보낸다)
/// - 로그인 됨 → 스플래시·로그인 전 화면·약관 상세·프로필·밴드 시작 화면에 있으면 홈으로
///   (밴드를 만들고 방 코드 팝업을 닫으면 세션이 바뀌어 홈으로 간다)
String? sessionRedirect(
  AsyncValue<Session?> session,
  String location, {
  bool allowDevEntry = false,
  bool holdOnLogin = false,
}) {
  // dev 위젯 모음은 로그인과 상관없이 연다 (dev flavor 라우터에만 등록된다).
  if (location == AppRoutes.devWidgets) return null;
  if (allowDevEntry && location == AppRoutes.devEntry) return null;
  if (allowDevEntry && location == AppRoutes.devVenueMap) return null;
  if (allowDevEntry && location == AppRoutes.devHome) return null;
  if (allowDevEntry && location == AppRoutes.devTicketPage) return null;
  if (session.isLoading && !session.hasError) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }
  final active = _activeSession(session);
  if (active == null) {
    return _signedOutRoutes.contains(location) ? null : AppRoutes.login;
  }
  if (active.nextStep == NextStep.terms) {
    return location == AppRoutes.login || _isTermsDetail(location)
        ? null
        : AppRoutes.login;
  }
  // 로그인한 뒤 알림 허용 팝업에 답할 때까지 로그인 화면에 머문다 (약관 동의는 답한 뒤).
  if (holdOnLogin && location == AppRoutes.login) return null;
  if (active.nextStep == NextStep.profile) {
    return _profileRoutes.contains(location)
        ? null
        : AppRoutes.onboardingProfile;
  }
  if (active.nextStep == NextStep.bandStart) {
    return _bandStartRoutes.contains(location) ||
            _profileRoutes.contains(location)
        ? null
        : AppRoutes.onboardingBand;
  }
  if (location == AppRoutes.splash ||
      _signedOutRoutes.contains(location) ||
      _isTermsDetail(location) ||
      _profileRoutes.contains(location) ||
      _bandStartRoutes.contains(location)) {
    return AppRoutes.home;
  }
  return null;
}

/// [configuration] 안에 전체 경로가 [path]인 `GoRoute`가 있는지.
/// 다른 작업이 만드는 화면(예: 공연 정보 수정)이 라우트 표에 들어온 뒤에만 그 화면으로 가는 버튼을 켜는 데 쓴다.
/// 전체 경로는 go_router가 매칭에 쓰는 `locationForRoute`로 구한다.
bool hasRoutePath(RouteConfiguration configuration, String path) {
  bool visit(Iterable<RouteBase> routes) => routes.any(
    (route) =>
        (route is GoRoute && configuration.locationForRoute(route) == path) ||
        visit(route.routes),
  );
  return visit(configuration.routes);
}

/// 주소의 공연 ID. 10진수 양의 정수만 받는다(`int.tryParse`는 `0xC` 같은 16진수도 받는다). 아니면 null.
int? _positiveIdFrom(String showId) =>
    RegExp(r'^[1-9][0-9]*$').hasMatch(showId) ? int.tryParse(showId) : null;

// 티켓 설정 첫 단계에서 읽은 라인업은 관객용 미리보기에도 사용한다.
final _ticketPreviewBandsLoaderProvider = Provider.autoDispose
    .family<Future<List<TicketPreviewBand>> Function(), int>(
      (ref, concertId) => () async {
        final lineup = await ref
            .read(lineupRepositoryProvider)
            .getLineup(concertId);
        return [
          for (final team in lineup.teams)
            TicketPreviewBand(
              name: team.band.name,
              order: team.lineupOrder,
              imageUrl: team.band.profileImageUrl,
              memberCount: team.band.memberCount,
              genres: [
                for (final code in team.band.genres)
                  concertGenreLabel(
                        code,
                        genreCustomName: team.band.genreCustomName,
                      ) ??
                      code,
              ],
              setlistPreview: team.setlistPreview,
              setlistTotalCount: team.setlistTotalCount,
            ),
        ];
      },
      dependencies: [lineupRepositoryProvider],
    );

/// 공연 페이지(`/shows/:showId`). 하단 탭 밖에 등록해 탭 바 없이 전체 화면으로 연다 (Figma 정보탭).
/// 정보 수정은 수정 화면(`AppRoutes.showEdit`)이 같은 라우트 표에 있을 때만 그 화면으로 push한다.
/// 스택에 이전 화면이 없으면(`go`로 바로 연 경우 등) 상단 버튼과 시스템 뒤로 가기 모두 홈으로 간다.
GoRoute concertShowRoute({
  String? nativeAppKey,
  String ticketWebHost = AppEnv.devTicketWebHost,
  bool usesConcertMock = false,
  bool usesChatFake = false,
}) => GoRoute(
  path: AppRoutes.show,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    final canEdit = hasRoutePath(
      GoRouter.of(context).configuration,
      AppRoutes.showEdit,
    );
    final isMockConcert =
        usesConcertMock && concertId == DevMockConcertRepository.mockConcertId;
    final creation = state.extra;
    Widget ticketSection(ConcertDetail concert, {required bool overview}) =>
        Consumer(
          builder: (context, ref, _) => ConcertTicketTab(
            applicationUriFor: (slug) =>
                AppRoutes.ticketApplicationUri(ticketWebHost, slug),
            overview: overview,
            onCreated: () =>
                ref.invalidate(concertDetailProvider(concert.concertId)),
            endedEntrySummary: concert.status == ConcertStatus.ended
                ? EndedEntrySummary(concertId: concert.concertId)
                : null,
            key: ValueKey(concert.concertId),
            concertId: concert.concertId,
            concertTitle: concert.title,
            concertPlace: concert.place,
            onEditConcert: canEdit && ConcertAccess(concert).canEdit
                ? () => context.push<void>(AppRoutes.showEditOf(showId))
                : null,
            venueMap: switch ((nativeAppKey, concert.coordinates)) {
              (final key?, final coordinates?) when key.trim().isNotEmpty =>
                ConcertVenueMap(
                  embedded: true,
                  nativeAppKey: key,
                  venue: ConcertVenue(
                    name: concert.place ?? '',
                    address: concert.address ?? '',
                    latitude: coordinates.latitude,
                    longitude: coordinates.longitude,
                  ),
                ),
              _ => null,
            },
            concert: TicketPreviewConcert(
              coordinates: concert.coordinates,
              posterImageUrl: concert.posterImageUrl,
              genres: concert.genreLabels,
              address: concert.address,
              endTime: concert.endTime,
            ),
            loadPreviewBands: ref.watch(
              _ticketPreviewBandsLoaderProvider(concert.concertId),
            ),
            isHostLeader: concert.myPermissions.isHostLeader,
            performDate: concert.performDate,
            startTime: concert.startTime,
          ),
        );

    void goHome() => context.go(AppRoutes.home);
    Future<bool> back() async {
      if (ModalRoute.of(context)?.isCurrent != true) return false;
      // 티켓 작성 단계가 뒤로 가기를 처리하면 공연 화면에 그대로 머문다.
      final handled = await Navigator.of(context).maybePop();
      if (!handled && context.mounted) goHome();
      return true;
    }

    return BackButtonListener(
      onBackButtonPressed: back,
      child: ConcertDetailView(
        concertId: concertId,
        takeCreation:
            creation is _CreatedConcert &&
                creation.id == concertId &&
                !isMockConcert
            ? () => creation.take(context)
            : null,
        nativeAppKey: nativeAppKey,
        initialTab: switch (ConcertPageTab.values
            .asNameMap()[state.uri.queryParameters[AppRoutes.showTabQuery]]) {
          ConcertPageTab.tickets when isMockConcert => ConcertPageTab.info,
          final tab => tab ?? ConcertPageTab.info,
        },
        chatAction:
            concertId != null &&
                !usesChatFake &&
                !isMockConcert &&
                hasRoutePath(
                  GoRouter.of(context).configuration,
                  AppRoutes.chatRoom,
                )
            ? ConcertChatEntry(
                key: ValueKey(concertId),
                concertId: concertId,
                onOpen: (id) => context.push<void>(AppRoutes.chatRoomOf(id)),
              )
            : null,
        onBack: back,
        onDeleted: goHome,
        onOpenReceivedInquiries:
            !isMockConcert &&
                !usesChatFake &&
                hasRoutePath(GoRouter.of(context).configuration, AppRoutes.chat)
            ? () => context.go(AppRoutes.chatReceived)
            : null,
        onEdit: canEdit
            ? () => context.push(AppRoutes.showEditOf(showId))
            : null,
        onBandTap:
            concertId != null &&
                hasRoutePath(
                  GoRouter.of(context).configuration,
                  AppRoutes.showSetlist,
                )
            ? (bandId) async {
                if (!context.mounted ||
                    ModalRoute.of(context)?.isCurrent != true) {
                  return;
                }
                await context.push<void>(
                  AppRoutes.showSetlistOf(showId, '$bandId'),
                );
              }
            : null,
        onCreateRecruitPost:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showRecruitNew,
            )
            ? () => context.push<void>(AppRoutes.showRecruitNewOf(showId))
            : null,
        onEditRecruitPost:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showRecruitEdit,
            )
            ? (postId) => context.push<void>(
                AppRoutes.showRecruitEditOf(showId, '$postId'),
              )
            : null,
        onViewRecruitPost:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.recruitDetail,
            )
            ? (postId) =>
                  context.push<void>(AppRoutes.recruitDetailOf('$postId'))
            : null,
        ticketTabBuilder: concertId == null || isMockConcert
            ? null
            : (concert) => ticketSection(concert, overview: false),
        onRefreshOverview: concertId == null || isMockConcert
            ? null
            : () async {
                final scope = ProviderScope.containerOf(context, listen: false);
                final page = liveTicketPageProvider(concertId);
                final sale = liveTicketSalesProvider(concertId);
                if (!scope.exists(page) ||
                    (scope.exists(sale) && scope.read(sale).isLoading)) {
                  return;
                }
                if (scope.read(page).isLoading) {
                  await scope.read(page.future);
                } else {
                  await scope.refresh(page.future);
                }
              },
        ticketOverviewBuilder: concertId == null || isMockConcert
            ? null
            : (concert) => ticketSection(concert, overview: true),
        scheduleTabBuilder: (concert) => ScheduleTab(
          concertId: concert.concertId,
          onOpenSchedule:
              hasRoutePath(
                GoRouter.of(context).configuration,
                AppRoutes.showSchedule,
              )
              ? (scheduleId) => context.push<void>(
                  AppRoutes.showScheduleOf(showId, '$scheduleId'),
                )
              : null,
        ),
        onAddSchedule:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showScheduleNew,
            )
            ? () => context.push<void>(AppRoutes.showScheduleNewOf(showId))
            : null,
        feedTabBuilder: (concert) => FeedTab(
          concertId: concert.concertId,
          isHostLeader: concert.myPermissions.isHostLeader,
          onEditPost:
              hasRoutePath(
                GoRouter.of(context).configuration,
                AppRoutes.showFeedPostEdit,
              )
              ? (feedId) => context.push<void>(
                  AppRoutes.showFeedPostEditOf(showId, '$feedId'),
                )
              : null,
          onOpenNotices:
              hasRoutePath(
                GoRouter.of(context).configuration,
                AppRoutes.showFeedNotices,
              )
              ? () => context.push<void>(AppRoutes.showFeedNoticesOf(showId))
              : null,
          onOpenPost:
              hasRoutePath(
                GoRouter.of(context).configuration,
                AppRoutes.showFeedPost,
              )
              ? (feedId) => context.push<void>(
                  AppRoutes.showFeedPostOf(showId, '$feedId'),
                )
              : null,
        ),
        onWriteFeedPost:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showFeedNew,
            )
            ? () => context.push<void>(AppRoutes.showFeedNewOf(showId))
            : null,
      ),
    );
  },
);

/// 공연 페이지 피드 탭에서 push하는 글쓰기(`feedId` 없음)·수정. 닫거나 저장하면 공연 페이지로 돌아간다.
/// 직접 연 주소도 닫으면 공연 페이지로 간다.
GoRoute feedPostWriteRoute({required bool editing}) => GoRoute(
  path: editing ? AppRoutes.showFeedPostEdit : AppRoutes.showFeedNew,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    final feedId = editing
        ? _positiveIdFrom(state.pathParameters['postId']!)
        : null;
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: editing && feedId == null
          ? FeedPostWriteView(concertId: null, onClose: close)
          : FeedPostWriteView(
              concertId: concertId,
              feedId: feedId,
              onClose: close,
            ),
    );
  },
);

/// 피드 탭 공지사항의 더보기에서 push하는 공지 전체 목록.
GoRoute feedNoticeListRoute() => GoRoute(
  path: AppRoutes.showFeedNotices,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: FeedNoticeListView(
        concertId: concertId,
        onBack: back,
        onOpenPost:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showFeedPost,
            )
            ? (feedId) => context.push<void>(
                AppRoutes.showFeedPostOf(showId, '$feedId'),
              )
            : null,
      ),
    );
  },
);

/// 피드 카드·공지에서 push하는 글 상세(댓글). 글을 지우거나 닫으면 이전 화면으로 돌아간다.
/// 직접 연 주소도 닫으면 공연 페이지로 간다.
GoRoute feedPostDetailRoute() => GoRoute(
  path: AppRoutes.showFeedPost,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    final feedId = _positiveIdFrom(state.pathParameters['postId']!);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: FeedPostDetailView(
        key: ValueKey((showId, feedId)),
        concertId: concertId,
        feedId: feedId,
        onBack: back,
        onEditPost:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showFeedPostEdit,
            )
            ? (id) => context.push<void>(
                AppRoutes.showFeedPostEditOf(showId, '$id'),
              )
            : null,
      ),
    );
  },
);

GoRoute concertEntryRoute({bool usesConcertMock = false}) => GoRoute(
  path: AppRoutes.showEntry,
  redirect: (_, state) {
    final concertId = _positiveIdFrom(state.pathParameters['showId']!);
    return concertId == null ||
            (usesConcertMock &&
                concertId == DevMockConcertRepository.mockConcertId)
        ? AppRoutes.home
        : null;
  },
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = int.parse(showId);
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.showOf(showId));
      }
    }

    return BackButtonListener(
      onBackButtonPressed: () async {
        if (ModalRoute.of(context)?.isCurrent != true) return false;
        // 열려 있는 확인 시트·검색을 먼저 닫고, 직접 진입한 경우에는 공연으로 돌아간다.
        final handled = await Navigator.of(context).maybePop();
        if (!handled && context.mounted) close();
        return true;
      },
      child: LiveConcertEntryView(
        key: ValueKey(showId),
        concertId: concertId,
        concertInfo: Consumer(
          builder: (context, ref, _) {
            final detail = ref
                .watch(concertDetailProvider(concertId))
                .asData
                ?.value;
            if (detail == null) return const SizedBox.shrink();
            final today = concertBusinessDate(
              ref.watch(myConcertsClockProvider)(),
            );
            final day = daysUntilLocalDate(detail.performDate, today) == 0
                ? '오늘'
                : formatLocalMonthDay(detail.performDate);
            final when = [?day, ?formatLocalTime(detail.startTime)].join(' ');
            return ShowMetaText([detail.title, if (when.isNotEmpty) when]);
          },
        ),
        onClose: close,
      ),
    );
  },
);

/// 공연 페이지 일정 탭에서 push하는 일정 등록(`scheduleId` 없음)과 일정 상세에서 push하는 수정.
/// 닫거나 저장하면 이전 화면으로 돌아간다. 직접 연 주소도 닫으면 공연 페이지로 간다.
GoRoute scheduleWriteRoute({required bool editing}) => GoRoute(
  path: editing ? AppRoutes.showScheduleEdit : AppRoutes.showScheduleNew,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    final scheduleId = editing
        ? _positiveIdFrom(state.pathParameters['scheduleId']!)
        : null;
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: ScheduleWriteView(
        // 수정 주소의 일정 ID가 잘못됐으면 없는 공연과 같이 안내한다.
        concertId: editing && scheduleId == null ? null : concertId,
        scheduleId: scheduleId,
        onClose: close,
        onPickPlace: pickSchedulePlace,
      ),
    );
  },
);

/// 공연 페이지 일정 탭에서 push하는 일정 상세. 삭제하거나 닫으면 이전 화면으로 돌아간다.
/// 직접 연 주소도 닫으면 공연 페이지로 간다.
GoRoute scheduleDetailRoute() => GoRoute(
  path: AppRoutes.showSchedule,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    final scheduleId = _positiveIdFrom(state.pathParameters['scheduleId']!);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: ScheduleDetailView(
        concertId: concertId,
        scheduleId: scheduleId,
        onBack: back,
        placeMapBuilder: schedulePlaceMap,
        onOpenPlace: openSchedulePlace,
        onEdit:
            hasRoutePath(
              GoRouter.of(context).configuration,
              AppRoutes.showScheduleEdit,
            )
            ? (id) => context.push<void>(
                AppRoutes.showScheduleEditOf(showId, '$id'),
              )
            : null,
      ),
    );
  },
);

/// 공연 페이지에서 push하는 모집 공고 작성. 생성 성공 알림 뒤 공연 정보로 복귀한다.
/// 직접 연 주소도 닫으면 공연 페이지로 간다.
GoRoute recruitPostCreateRoute() => GoRoute(
  path: AppRoutes.showRecruitNew,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: RecruitPostCreateView(
        concertId: concertId,
        onClose: close,
        onPostCreated: () =>
            _track(context, 'recruit_post_created', {'concert_id': ?concertId}),
        onCreated: close,
      ),
    );
  },
);

/// 참여 밴드에서 push하는 읽기 전용 프로필. 직접 연 주소도 닫으면 공연 정보로 돌아간다.
GoRoute concertBandRoute({
  bool usesConcertMock = false,
  bool usesChatFake = false,
}) => GoRoute(
  path: AppRoutes.showBand,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    final isRemoteConcert =
        concertId != null &&
        !(usesConcertMock &&
            concertId == DevMockConcertRepository.mockConcertId);
    final routes = GoRouter.of(context).configuration;
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) close();
      },
      child: ConcertBandProfileView(
        concertId: concertId,
        bandId: _positiveIdFrom(state.pathParameters['bandId']!),
        onClose: close,
        bandDetailsBuilder: isRemoteConcert
            ? (bandId) => ReadOnlyBandProfileContent(
                bandId: bandId,
                onConcertTap: hasRoutePath(routes, AppRoutes.show)
                    ? (id) => context.push<void>(AppRoutes.showOf('$id'))
                    : null,
              )
            : null,
        inquiryAction:
            !isRemoteConcert ||
                usesChatFake ||
                !hasRoutePath(routes, AppRoutes.chatRoom)
            ? null
            : (target) => BandProfileInquiryButton(
                key: ValueKey(target),
                targetBandId: target,
                onOpenRoom: (id) => context.push(AppRoutes.chatRoomOf(id)),
              ),
      ),
    );
  },
);

/// 밴드 프로필(`/bands/:bandId`, 기능명세서 6). 하단 탭 밖에 등록해 어느 화면에서든 push로 연다.
/// 공연 카드를 누르면 공연 페이지를 그 위에 쌓는다.
/// 스택에 이전 화면이 없으면(`go`로 바로 연 경우 등) 닫기와 시스템 뒤로 가기 모두 홈으로 간다.
GoRoute bandProfileRoute({bool usesChatFake = false}) => GoRoute(
  path: AppRoutes.band,
  builder: (context, state) => PopScope(
    canPop: context.canPop(),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) context.go(AppRoutes.home);
    },
    child: BandProfileView(
      bandId: _positiveIdFrom(state.pathParameters['bandId']!),
      onClose: () => _leave(context),
      onConcertTap: (concertId) => context.push(AppRoutes.showOf('$concertId')),
      onEdit: () =>
          context.push(AppRoutes.bandEditOf(state.pathParameters['bandId']!)),
      inquiryAction: usesChatFake
          ? null
          : (target) => BandProfileInquiryButton(
              key: ValueKey(target),
              targetBandId: target,
              onOpenRoom: (id) => context.push<void>(AppRoutes.chatRoomOf(id)),
            ),
    ),
  ),
);

/// 밴드 프로필 수정(`/bands/:bandId/edit`, 기능명세서 50). 프로필의 "프로필 수정하기"가 push한다.
/// 잘못된 주소는 없는 밴드(-1)로 보고 화면이 "수정할 수 없음"을 보인다.
/// 저장하면 프로필로 돌아가고, 프로필은 ViewModel이 다시 읽게 해 둔다.
GoRoute bandEditRoute() => GoRoute(
  path: AppRoutes.bandEdit,
  builder: (context, state) => BandEditView(
    bandId: _positiveIdFrom(state.pathParameters['bandId']!) ?? -1,
    onClose: () => _leave(context),
    onSaved: () => _leave(context),
  ),
);

/// 공연 페이지의 공고 관리에서 push하는 모집 공고 수정. 닫거나 저장하면 공연 페이지로 돌아간다.
GoRoute recruitPostEditRoute({bool usesConcertMock = false}) => GoRoute(
  path: AppRoutes.showRecruitEdit,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final concertId = _positiveIdFrom(showId);
    // 목업 공연의 공고 주소는 음수만 받는다. 오래된 목업 주소를 원격 편집으로 보내지 않는다.
    final text = state.pathParameters['postId']!;
    final postId = switch (concertId) {
      null => null,
      DevMockConcertRepository.mockConcertId when usesConcertMock =>
        RegExp(r'^-[1-9][0-9]*$').hasMatch(text) ? int.tryParse(text) : null,
      _ => _positiveIdFrom(text),
    };
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(
          concertId == null ? AppRoutes.home : AppRoutes.showOf(showId),
        );
      }
    }

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: RecruitPostEditView(
        recruitPostId: postId,
        onClose: close,
        onSaved: close,
      ),
    );
  },
);

/// 모집 공고 상세. 하단 탭 없는 전체 화면이라 탭 branch가 아닌 최상위에 둔다
/// (`/recruit/search`처럼 탭 아래 붙은 경로가 먼저 맞는다). 바로 들어온 주소에서 뒤로 가면(앱바·시스템 모두) 팀 모집 탭으로 간다.
GoRoute recruitPostDetailRoute({bool usesConcertMock = false}) => GoRoute(
  path: AppRoutes.recruitDetail,
  builder: (context, state) {
    final text = state.pathParameters['postId']!;
    // 목업 공고는 음수 ID다(MOCK_CONCERT에서만). 서버로는 보내지 않고 목업 저장소가 이번 세션 공고인지 확인한다.
    final postId = usesConcertMock && RegExp(r'^-[1-9][0-9]*$').hasMatch(text)
        ? int.tryParse(text)
        : _positiveIdFrom(text);
    void back() =>
        context.canPop() ? context.pop() : context.go(AppRoutes.recruit);
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: RecruitInquiryComposition(
        recruitPostId: postId,
        onBack: back,
        onOpenReceivedInquiries: () => context.go(AppRoutes.chatReceived),
        onOpenRoom: (roomId) =>
            context.push<void>(AppRoutes.chatRoomOf(roomId)),
        onOpenBand: (bandId) => context.push<void>(AppRoutes.bandOf('$bandId')),
        onEdit: (concertId, postId) => context.push<void>(
          AppRoutes.showRecruitEditOf('$concertId', '$postId'),
        ),
      ),
    );
  },
);

/// 쌓인 화면이면 닫고, 바로 들어온 화면이면 홈으로 간다.
void _leave(BuildContext context, [Object? result]) =>
    context.canPop() ? context.pop(result) : context.go(AppRoutes.home);

/// 마이페이지에서 연 밴드 시작이 끝났다 (만들었거나 합류했다). 내 밴드를 다시 읽고 [location]으로 간다.
/// 기본은 마이페이지다. 합류 팝업의 "홈으로 가기"는 글자대로 홈으로 보낸다.
void _finishMyBandStart(
  Ref ref,
  BuildContext context, {
  String location = AppRoutes.my,
}) {
  ref.read(bandMembersRevisionProvider.notifier).bump();
  context.go(location);
}

/// URL이나 복원 상태가 아닌, 생성 직후 같은 로그인 범위의 상세만 한 번 받는 신호.
class _CreatedConcert {
  _CreatedConcert(this.id, this._owner);

  final int id;
  ProviderContainer? _owner;

  bool take(BuildContext context) {
    final owner = _owner;
    _owner = null;
    return identical(owner, ProviderScope.containerOf(context, listen: false));
  }
}

void _finishConcertCreation(BuildContext context, int id) {
  if (!context.mounted) return;
  final router = GoRouter.of(context);
  final scope = ProviderScope.containerOf(context, listen: false);
  if (router.state.matchedLocation != AppRoutes.showNew ||
      scope.read(concertCreationSessionProvider) == null) {
    return;
  }
  if (id <= 0) {
    _leave(context, id);
    return;
  }
  _track(context, 'concert_created', {'concert_id': id});
  final detail = AppRoutes.showOf('$id');
  final creation = _CreatedConcert(id, scope);
  if (router.canPop()) {
    router.pop(id);
    router.push<void>(detail, extra: creation);
  } else {
    router.go(detail, extra: creation);
  }
}

/// 최상위 라우트 함수는 ref가 없어 화면의 ProviderScope에서 분석을 꺼낸다.
void _track(
  BuildContext context,
  String event,
  Map<String, Object> properties,
) => ProviderScope.containerOf(
  context,
  listen: false,
).read(analyticsProvider).track(event, properties);

Future<Map<String, String>> _venueRegionNames(Ref ref) async {
  try {
    final regions = await ref
        .read(recruitPostListRepositoryProvider)
        .fetchRegions();
    return {for (final region in regions) region.code: region.name};
  } on Exception {
    return const {};
  }
}

/// 세션 상태는 `ref.listen`으로 구독해 `refreshListenable`에 연결한다.
/// `ref.watch`로 GoRouter를 다시 만들면 내비게이션 스택이 초기화되므로 쓰지 않는다.
final routerProvider = Provider<GoRouter>(
  (ref) {
    // flavor는 앱 실행 중 바뀌지 않으므로 read로 한 번만 읽는다.
    final env = ref.read(appEnvProvider);
    GoRoute venueSearchRoute(String Function(GoRouterState) searchPath) =>
        GoRoute(
          path: AppRoutes.venueSearchSegment,
          builder: (context, state) => ConcertVenueSearchView(
            javascriptAppKey: env.kakaoMapJavascriptKey,
            onConfirmVenue: (venue) async {
              // 위치 확인 중 기존 지역 목록을 미리 읽는다. 목록 오류로 장소 선택을 막지 않는다.
              final regions = _venueRegionNames(ref);
              final selected = await context.push<ConcertVenue>(
                AppRoutes.venueConfirmOf(searchPath(state)),
                extra: venue,
              );
              if (selected == null) return null;
              return selected.withRegionFrom(await regions);
            },
          ),
          routes: [
            GoRoute(
              path: AppRoutes.venueConfirmSegment,
              redirect: (_, state) =>
                  state.extra is ConcertVenue ? null : searchPath(state),
              builder: (_, state) => ConcertVenueConfirmationView(
                venue: state.extra! as ConcertVenue,
                nativeAppKey: env.kakaoNativeAppKey,
              ),
            ),
          ],
        );

    Widget Function(int)? bandInquiryFromList(BuildContext context) =>
        env.isDev && env.chatFakeEnabled
        ? null
        : (target) => BandProfileInquiryButton(
            targetBandId: target,
            showRetry: false,
            onOpenRoom: (id) => context.push<void>(AppRoutes.chatRoomOf(id)),
          );
    final isDev = env.isDev;
    final homeReselections = env.usesConcertMock ? ValueNotifier<int>(0) : null;
    final session = ValueNotifier(ref.read(sessionProvider));
    // 알림 허용 팝업에 답하면 로그인 화면에서 다음 화면으로 보낸다.
    final permissionAsked = ValueNotifier(0);
    bool holdOnLogin() =>
        ref.read(notificationPermissionViewModelProvider) != false;
    ref.listen(
      notificationPermissionViewModelProvider,
      (_, _) => permissionAsked.value++,
    );
    bool supportsSetlist(int concertId, int bandId) {
      if (env.usesConcertMock && _activeSession(session.value) != null) {
        final concerts = ref.read(sessionConcertRepositoryProvider);
        if (concerts is DevMockConcertSession) {
          return concerts.lineup.supportsEditing(concertId, bandId: bandId);
        }
      }
      return ref
          .read(lineupRepositoryProvider)
          .supportsEditing(concertId, bandId: bandId);
    }

    final rootNavigator = GlobalKey<NavigatorState>();
    late final GoRouter router;
    String? pendingLineup;
    // 세션 복원·로그인·필수 온보딩 동안만 메모리에 남긴다.
    String? pendingBandInvite;
    // 원격 및 dev fake 모두 첫 채팅 진입 전 만료를 기록한다.
    void clearConcertCreationSession() {
      if (ref.exists(concertCreationRepositoryProvider)) {
        ref.read(concertCreationRepositoryProvider).clearSession();
      } else if (ref.exists(hostBandRepositoryProvider)) {
        final bands = ref.read(hostBandRepositoryProvider);
        if (bands is RemoteHostBandRepository) bands.clearSession();
      }
    }

    ref.listen(chatSessionGateProvider, (previous, open) {
      if (previous == true && !open) clearConcertCreationSession();
    }, fireImmediately: true);
    // 대표자 위임·내보내기 뒤에는 공연 만들기의 주최 밴드 목록만 다시 받는다 (로컬 미리보기는 그대로).
    ref.listen(bandMembersRevisionProvider, (_, _) {
      final bands = ref.read(hostBandRepositoryProvider);
      if (bands is RemoteHostBandRepository) bands.clearSession();
    });
    ref.listen(sessionProvider, (previous, next) {
      final previousToken = _activeSession(previous)?.accessToken;
      final nextToken = _activeSession(next)?.accessToken;
      if (previousToken != null && previousToken != nextToken) {
        pendingLineup = null;
        pendingBandInvite = null;
        if (AppRoutes.isBandInvite(router.routeInformationProvider.value.uri)) {
          // 이전 계정에서 열어 둔 확인 화면을 새 초대로 다시 보관하지 않는다.
          router.go(AppRoutes.splash);
        }
        if (ref.exists(lineupRepositoryProvider)) {
          ref.invalidate(lineupRepositoryProvider);
        }
        clearConcertCreationSession();
      }
      if (isDev && previousToken != nextToken) {
        ref.invalidate(ticketSettingsStoreProvider);
        if (ref.exists(ticketPageRepositoryProvider)) {
          ref.invalidate(ticketPageRepositoryProvider);
        }
      }
      if (previousToken != nextToken) {
        ref.invalidate(myConcertsViewModelProvider);
        ref.invalidate(myConcertsRepositoryProvider);
        // 목록과 프로필의 내 밴드 여부·멤버 정보는 현재 계정의 응답만 쓴다.
        ref.invalidate(myBandsProvider);
        ref.invalidate(bandProfileProvider);
        ref.invalidate(myProfileProvider);
      }
      session.value = next;
      if (previousToken != null && nextToken == null) {
        // 저장이 한 프레임 안에 끝나도 이전 계정의 보호 경로를 다시 매칭하지 않는다.
        pendingLineup = null;
        final location = router.routeInformationProvider.value.uri.path;
        final redirect = sessionRedirect(next, location, allowDevEntry: isDev);
        if (redirect != null) router.go(redirect);
      }
    });

    router = GoRouter(
      navigatorKey: rootNavigator,
      initialLocation: AppRoutes.splash,
      refreshListenable: Listenable.merge([session, permissionAsked]),
      observers: [concertEditRouteObserver],
      redirect: (context, state) {
        final location = state.matchedLocation;
        final redirect = sessionRedirect(
          session.value,
          location,
          allowDevEntry: isDev,
          holdOnLogin: holdOnLogin(),
        );
        final destination = AppRoutes.lineupDestination(state.uri);
        final step = _activeSession(session.value)?.nextStep;
        final canJoin = step == NextStep.home || step == NextStep.bandStart;
        if (AppRoutes.isBandInvite(state.uri)) {
          pendingLineup = null;
          final invite = AppRoutes.bandInviteDestination(
            state.uri,
            env.ticketWebHost,
          );
          // 이미 열린 확인 화면의 세션 갱신은 새 초대가 아니다.
          if (!canJoin || pendingBandInvite != invite) {
            pendingBandInvite = canJoin ? null : invite;
          }
          if (invite == null) return redirect ?? AppRoutes.home;
          if (canJoin) return state.uri.toString() == invite ? null : invite;
          return redirect;
        }
        if (destination != null) pendingBandInvite = null;
        // 로그인·프로필 저장 후 연속으로 redirect가 호출될 수 있다.
        // 실제 확인 화면을 만들기 전까지는 동일한 초대로 안내한다.
        if (canJoin &&
            pendingBandInvite != null &&
            !(location == AppRoutes.login && redirect == null)) {
          return pendingBandInvite;
        }
        if (redirect != null && destination != null) {
          pendingLineup = destination;
        } else if (location != AppRoutes.login &&
            location != AppRoutes.splash &&
            !_isTermsDetail(location)) {
          pendingLineup = null;
        }
        if (redirect == AppRoutes.home && pendingLineup != null) {
          final restored = pendingLineup;
          pendingLineup = null;
          return restored;
        }
        // 인증 복원이 먼저 끝난 직접 진입도 보관 후 복원한 경로와 같아야 한다.
        if (redirect == null &&
            destination != null &&
            state.uri.toString() != destination) {
          return destination;
        }
        return redirect;
      },
      routes: [
        if (isDev)
          GoRoute(
            path: AppRoutes.devTicketPage,
            builder: (context, state) => const TicketManagementPreview(),
          ),
        if (isDev)
          GoRoute(
            path: AppRoutes.devWidgets,
            builder: (context, state) => WidgetGalleryView(
              initialFolder: state.uri.queryParameters['folder'],
              onOpenEntry: () => context.push(AppRoutes.devEntry),
              onOpenHome: () => context.push(AppRoutes.devHome),
              onOpenVenueMap: () => context.push(AppRoutes.devVenueMap),
            ),
          ),
        if (isDev)
          GoRoute(
            path: AppRoutes.devVenueMap,
            builder: (context, state) => ConcertVenueMapPreview(
              nativeAppKey: env.kakaoNativeAppKey,
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.devWidgets),
            ),
          ),
        if (isDev)
          GoRoute(
            path: AppRoutes.devHome,
            builder: (context, state) => DevHomeDemo(
              canPop: context.canPop(),
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.devWidgets),
            ),
          ),
        if (isDev)
          GoRoute(
            path: AppRoutes.devEntry,
            builder: (context, state) => EntryDemoRoot(
              canPop: context.canPop(),
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.devWidgets);
                }
              },
            ),
          ),
        // 세션 redirect가 먼저 돈다. 로그인 전이면 로그인, 읽는 중이면 스플래시로 간다.
        GoRoute(path: AppRoutes.root, redirect: (_, _) => AppRoutes.home),
        GoRoute(
          path: AppRoutes.splash,
          builder: (context, state) => const SplashView(),
        ),
        GoRoute(
          path: AppRoutes.login,
          // push: 약관 상세를 로그인 화면·약관 동의 시트 위에 쌓아 뒤로 가면 시트로 돌아온다.
          // 로그인에 성공하면 로그인 화면에 머문 채 "알림을 받아볼까요?"를 먼저 한 번 묻고,
          // 답한 뒤에 새 사용자의 약관 동의 시트를 띄운다.
          builder: (context, state) => Consumer(
            builder: (context, ref, _) => NotificationPermissionPrompt(
              ready: _activeSession(ref.watch(sessionProvider)) != null,
              child: LoginView(
                holdTerms:
                    ref.watch(notificationPermissionViewModelProvider) != false,
                onViewTerm: (term) =>
                    context.push(AppRoutes.termsDetailOf(term.id)),
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.termsDetail,
          // 경로는 termsDetailOf로만 만들어 숫자다. 아니면 없는 약관으로 보고 빈 화면을 보인다.
          builder: (context, state) => TermsDetailView(
            termId: int.tryParse(state.pathParameters['termId']!) ?? -1,
          ),
        ),
        GoRoute(
          path: AppRoutes.onboardingProfile,
          // push: 사진 화면을 정보 화면 위에 쌓아 두 화면이 같은 입력을 본다.
          builder: (context, state) => ProfileInfoView(
            onNext: () => context.push(AppRoutes.onboardingProfilePhoto),
            // 세션이 비면 redirect가 로그인 화면으로 옮긴다.
            onLeave: () => ref.read(sessionProvider.notifier).logout(),
          ),
          routes: [
            GoRoute(
              path: 'photo',
              builder: (context, state) => ProfilePhotoView(
                onBack: () => context.pop(),
                // 처음 저장했든 고쳤든 다음은 밴드 시작이다. 세션이 홈이 됐으면 redirect가 홈으로 옮긴다.
                onSaved: () => context.go(AppRoutes.onboardingBand),
              ),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.bandInvite,
          builder: (context, state) {
            if (pendingBandInvite == state.uri.path) pendingBandInvite = null;
            final code = state.pathParameters['code']!;
            final owner = _activeSession(session.value);
            return BandInviteView(
              key: ValueKey(code),
              code: code,
              onCancel: () => context.go(
                owner?.nextStep == NextStep.bandStart
                    ? AppRoutes.onboardingBand
                    : AppRoutes.home,
              ),
              onMembershipConfirmed: (bandId) async {
                if (owner == null ||
                    _activeSession(session.value)?.accessToken !=
                        owner.accessToken) {
                  return true;
                }
                if (owner.nextStep == NextStep.bandStart) {
                  try {
                    await ref
                        .read(sessionProvider.notifier)
                        .updateNextStep(NextStep.home);
                  } catch (_) {
                    return false;
                  }
                }
                if (context.mounted &&
                    _activeSession(session.value)?.accessToken ==
                        owner.accessToken &&
                    router.routeInformationProvider.value.uri.path ==
                        state.uri.path) {
                  ref.read(bandMembersRevisionProvider.notifier).bump();
                  context.go(
                    bandId == null
                        ? AppRoutes.home
                        : AppRoutes.bandOf('$bandId'),
                  );
                }
                return true;
              },
            );
          },
        ),
        GoRoute(
          path: AppRoutes.onboardingBand,
          // push: 새 밴드 화면들을 차례로 쌓아 모두 같은 입력(BandCreateViewModel)을 본다.
          builder: (context, state) => BandStartView(
            onCreate: () => context.push(AppRoutes.onboardingBandNew),
            // 저장한 개인 프로필을 고친다. 시스템 뒤로 가기는 이 화면으로 돌아온다.
            onBack: () => context.push(AppRoutes.onboardingProfile),
            // 밴드에 합류했다: 생성과 같이 다음은 홈이다 (docs/api/band-join.md).
            // 세션이 바뀌면 redirect가 홈으로 옮긴다.
            onJoined: () => ref
                .read(sessionProvider.notifier)
                .updateNextStep(NextStep.home),
            // 팝업에서 밴드 프로필 보기: 홈 대신 프로필을 연다. 밑에 쌓인 화면이 없어
            // 프로필의 닫기·뒤로 가기는 홈으로 간다 (bandProfileRoute).
            onOpenBand: (bandId) async {
              final router = GoRouter.of(context);
              await ref
                  .read(sessionProvider.notifier)
                  .updateNextStep(NextStep.home);
              router.go(AppRoutes.bandOf('$bandId'));
            },
          ),
          routes: [
            GoRoute(
              path: 'new',
              builder: (context, state) => BandBasicsView(
                onBack: () => context.pop(),
                onNext: () => context.push(AppRoutes.onboardingBandNewDetails),
              ),
              routes: [
                GoRoute(
                  path: 'details',
                  builder: (context, state) => BandDetailsView(
                    onBack: () => context.pop(),
                    onNext: () =>
                        context.push(AppRoutes.onboardingBandNewPhoto),
                  ),
                  routes: [
                    GoRoute(
                      path: 'photo',
                      builder: (context, state) => BandPhotoView(
                        onBack: () => context.pop(),
                        // 밴드가 생겼다: 서버 규칙상 다음은 홈이다 (docs/api/band-create.md).
                        // 세션이 바뀌면 redirect가 홈으로 옮긴다.
                        onCreated: (_) => ref
                            .read(sessionProvider.notifier)
                            .updateNextStep(NextStep.home),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.showNew,
          // 주최 밴드가 지정되지 않았으면 진입 화면이 대표 밴드를 조회한다.
          pageBuilder: (context, state) => CustomTransitionPage<int>(
            key: state.pageKey,
            // 밴드 선택 중에는 이전 화면 위에 시트만 겹쳐 보인다.
            opaque: false,
            transitionsBuilder: (_, _, _, child) => child,
            child: ConcertCreationEntry(
              hostBand: switch (state.extra) {
                final HostBand band => band,
                _ => null,
              },
              onClose: () => _leave(context),
              onSearchVenue: () =>
                  context.push<ConcertVenue>(AppRoutes.showNewPlace),
              onCreated: (id) => _finishConcertCreation(context, id),
            ),
          ),
          routes: [venueSearchRoute((_) => AppRoutes.showNewPlace)],
        ),
        GoRoute(
          path: AppRoutes.showEdit,
          routes: [
            venueSearchRoute(
              (state) =>
                  AppRoutes.showEditPlaceOf(state.pathParameters['showId']!),
            ),
          ],
          builder: (context, state) => ConcertEditView(
            onSearchVenue: () => context.push<ConcertVenue>(
              AppRoutes.showEditPlaceOf(state.pathParameters['showId']!),
            ),
            onDeleted: () => context.go(AppRoutes.home),
            concertId:
                int.tryParse(state.pathParameters['showId']!, radix: 10) ?? -1,
            onClose: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
            onSaved: () => context.canPop()
                ? context.pop(true)
                : context.go(AppRoutes.home),
          ),
        ),
        // 마이페이지 "수정하기". 수정 시안이 없어 온보딩 프로필 두 화면을 수정용으로 쓴다.
        // 하단 탭 없이 전체 화면이고, 사진 화면은 정보 화면 위에 쌓여 같은 입력을 본다.
        GoRoute(
          path: AppRoutes.myProfileEdit,
          builder: (context, state) => ProfileInfoView(
            editing: true,
            onNext: () => context.push(AppRoutes.myProfileEditPhoto),
            onLeave: () => _leave(context),
          ),
          routes: [
            GoRoute(
              path: AppRoutes.myProfileEditPhotoSegment,
              builder: (context, state) => ProfilePhotoView(
                editing: true,
                onBack: () => context.pop(),
                // 정보·사진 두 화면을 함께 닫고 마이페이지 위쪽 프로필을 다시 읽는다.
                onSaved: () {
                  ref.invalidate(myProfileProvider);
                  context.go(AppRoutes.my);
                },
              ),
            ),
          ],
        ),
        // 마이페이지 내 밴드 "+": 온보딩 밴드 시작 화면들을 단계 표시 없이 다시 쓴다.
        // 세션은 이미 홈이라 바꾸지 않는다. 만들면 내 밴드를 다시 읽고 마이페이지로 돌아오고,
        // 합류 팝업은 "홈으로 가기"면 홈, "밴드 프로필 보기"면 마이페이지 위에 그 밴드 프로필을 연다.
        GoRoute(
          path: AppRoutes.myBandStart,
          builder: (context, state) => BandStartView(
            showSteps: false,
            onCreate: () => context.push(AppRoutes.myBandNew),
            onBack: () => _leave(context),
            onJoined: () =>
                _finishMyBandStart(ref, context, location: AppRoutes.home),
            onOpenBand: (bandId) {
              final router = GoRouter.of(context);
              _finishMyBandStart(ref, context);
              router.push(AppRoutes.bandOf('$bandId'));
            },
          ),
          routes: [
            GoRoute(
              path: 'new',
              builder: (context, state) => BandBasicsView(
                showSteps: false,
                onBack: () => context.pop(),
                onNext: () => context.push(AppRoutes.myBandNewDetails),
              ),
              routes: [
                GoRoute(
                  path: 'details',
                  builder: (context, state) => BandDetailsView(
                    showSteps: false,
                    onBack: () => context.pop(),
                    onNext: () => context.push(AppRoutes.myBandNewPhoto),
                  ),
                  routes: [
                    GoRoute(
                      path: 'photo',
                      builder: (context, state) => BandPhotoView(
                        showSteps: false,
                        onBack: () => context.pop(),
                        onCreated: (_) => _finishMyBandStart(ref, context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        // 홈 상단 톱니가 여는 설정. 하단 탭 없이 전체 화면이다.
        GoRoute(
          path: AppRoutes.settings,
          builder: (context, state) => Consumer(
            builder: (context, ref, _) {
              // 탈퇴는 설정 화면이 닫힌 뒤에 끝날 수 있어 화면 ref 대신 앱 container로 세션을 지운다.
              final container = ProviderScope.containerOf(
                context,
                listen: false,
              );
              final settingsSession = ref.watch(sessionProvider).asData?.value;
              return SettingsView(
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.go(AppRoutes.home),
                onSignOut: () async {
                  ref.read(chatSessionGateProvider.notifier).close();
                  await ref.read(sessionProvider.notifier).logout();
                },
                onOpenTerms: () => context.push(
                  AppRoutes.settingsTermOf(TermDocumentView.serviceCode),
                ),
                onOpenPrivacy: () => context.push(
                  AppRoutes.settingsTermOf(TermDocumentView.privacyCode),
                ),
                onOpenContact: () => context.push(AppRoutes.settingsContact),
                notifications: const NotificationSettingsSection(),
                analyticsConsent: const AnalyticsConsentRow(),
                withdrawal: WithdrawalRow(
                  onWithdrawn: () async {
                    // 늦게 끝난 탈퇴가 새 계정의 세션을 지우지 않게 한다.
                    final stillCurrent = identical(
                      settingsSession,
                      container.read(sessionProvider).asData?.value,
                    );
                    if (stillCurrent) {
                      container.read(chatSessionGateProvider.notifier).close();
                      await container.read(sessionProvider.notifier).signOut();
                    }
                  },
                  // 위임하러 가기 → 위임이 필요한 밴드의 프로필.
                  onOpenBand: (bandId) =>
                      context.push<void>(AppRoutes.bandOf('$bandId')),
                ),
                loginProvider: ref.watch(sessionProvider).value?.provider,
                appVersion: ref.watch(appVersionProvider).value,
              );
            },
          ),
          routes: [
            GoRoute(
              path: AppRoutes.settingsContactSegment,
              builder: (context, state) =>
                  ContactView(onBack: () => _leave(context)),
            ),
            GoRoute(
              path: AppRoutes.settingsTermSegment,
              builder: (context, state) {
                final code = state.pathParameters['code']!;
                return TermDocumentView(
                  code: code,
                  title: code == TermDocumentView.privacyCode
                      ? '개인정보 처리방침'
                      : '이용약관',
                );
              },
            ),
          ],
        ),
        // 홈 상단 종과 푸시 알림이 여는 알림 화면. 하단 탭 없이 전체 화면이다.
        GoRoute(
          path: AppRoutes.notifications,
          builder: (context, state) => NotificationListView(
            onBack: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
            onOpenTarget: (target) =>
                context.push<void>(notificationTargetPath(target)),
          ),
        ),
        GoRoute(
          path: AppRoutes.ticketBooking,
          builder: (context, state) => TicketBookingRedirect(
            bookingId: _positiveIdFrom(state.pathParameters['bookingId']!),
            onFound: (concertId) => context.pushReplacement(
              AppRoutes.showOf('$concertId', tab: ConcertPageTab.tickets.name),
            ),
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.notifications),
          ),
        ),
        // 하단 탭. 탭마다 스택을 따로 유지한다. 순서 = MainShell의 탭 순서.
        // 탭 안에서 이어지는 화면은 해당 branch의 routes 아래에 붙인다.
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) => MainShell(
            navigationShell: navigationShell,
            onReselectHome: homeReselections == null
                ? null
                : () => homeReselections.value++,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.home,
                  // 홈 종 점은 서버 안 읽은 수로 그린다.
                  builder: (context, state) => Consumer(
                    builder: (context, homeRef, _) {
                      final hasUnreadNotifications =
                          (homeRef
                                  .watch(notificationUnreadCountProvider)
                                  .value ??
                              0) >
                          0;
                      HomeView home({
                        Widget? demo,
                        Widget? concerts,
                        bool active = true,
                        RefreshCallback? onRefresh,
                      }) => HomeView(
                        hasUnreadNotifications: hasUnreadNotifications,
                        onCreateConcert: () => context.push(AppRoutes.showNew),
                        onFindRecruitments: () => context.go(AppRoutes.recruit),
                        onOpenNotifications: () =>
                            context.push(AppRoutes.notifications),
                        onOpenSettings: () => context.push(AppRoutes.settings),
                        operations: demo,
                        concerts: concerts,
                        onRefresh: onRefresh,
                        band: demo == null
                            ? LiveHomeBandSection(isActive: active)
                            : null,
                        recruiting: HomeRecruitingSection(
                          isActive: active,
                          hasConcerts: concerts != null || demo != null,
                          onSeeAll: () => context.go(AppRoutes.recruit),
                          onOpenPost: (postId) => context.push(
                            AppRoutes.recruitDetailOf('$postId'),
                          ),
                        ),
                      );
                      if (env.usesConcertMock) {
                        return DevHomeDemo(
                          homeReselections: homeReselections,
                          buildHome: (demo) => home(demo: demo),
                        );
                      }
                      final router = GoRouter.of(context);
                      bool isActive() =>
                          router
                              .routerDelegate
                              .currentConfiguration
                              .lastOrNull
                              ?.pageKey ==
                          state.pageKey;
                      void open(String path) {
                        if (context.mounted && isActive()) {
                          router.push<void>(path);
                        }
                      }

                      return ListenableBuilder(
                        listenable: router.routerDelegate,
                        builder: (_, _) => LiveHomeOperationsSection(
                          isActive: isActive(),
                          onCreate: () => open(AppRoutes.showNew),
                          applicationUriFor: (slug) =>
                              AppRoutes.ticketApplicationUri(
                                env.ticketWebHost,
                                slug,
                              ),
                          homeBuilder: (concerts, refresh) => home(
                            concerts: concerts,
                            active: isActive(),
                            onRefresh: () async {
                              if (!isActive()) return;
                              await Future.wait<Object?>([
                                refresh(),
                                if (homeRef.exists(myBandsProvider))
                                  AsyncValue.guard(
                                    () =>
                                        homeRef.read(myBandsProvider).isLoading
                                        ? homeRef.read(myBandsProvider.future)
                                        : homeRef.refresh(
                                            myBandsProvider.future,
                                          ),
                                  ),
                                if (homeRef.exists(homeRecruitingProvider))
                                  homeRef
                                      .read(homeRecruitingProvider.notifier)
                                      .refresh(),
                              ]);
                            },
                          ),
                          onOpenDetail: (id) => open(AppRoutes.showOf('$id')),
                          onOpenTickets: (id) => open(
                            AppRoutes.showOf(
                              '$id',
                              tab: ConcertPageTab.tickets.name,
                            ),
                          ),
                          onOpenEntry: (id) =>
                              open(AppRoutes.showEntryOf('$id')),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.recruit,
                  builder: (context, state) => RecruitmentListView(
                    onSearch: () => context.push(AppRoutes.recruitSearch),
                    onOpenFavorites: () => context.go(AppRoutes.mySavedPosts),
                    bandInquiryAction: bandInquiryFromList(context),
                    onOpenBand: (bandId) =>
                        context.push<void>(AppRoutes.bandOf('$bandId')),
                    onOpenPost: (postId) =>
                        context.push(AppRoutes.recruitDetailOf('$postId')),
                  ),
                  routes: [
                    // 검색은 하단 탭 없이 전체 화면이다(Figma 1946:17714). 탭 화면은 아래에 남아
                    // 최근 검색어를 붙잡아 둔다.
                    GoRoute(
                      path: AppRoutes.recruitSearchSegment,
                      parentNavigatorKey: rootNavigator,
                      builder: (context, state) => RecruitSearchView(
                        bandInquiryAction: bandInquiryFromList(context),
                        onOpenBand: (bandId) =>
                            context.push<void>(AppRoutes.bandOf('$bandId')),
                        onBack: () => context.pop(),
                        onOpenPost: (postId) =>
                            context.push(AppRoutes.recruitDetailOf('$postId')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.chat,
                  builder: (context, state) => ValueListenableBuilder(
                    valueListenable: GoRouter.of(context)
                        .routeInformationProvider,
                    builder: (context, route, _) => ChatComposition(
                      builder: (context, controls, target) => ChatListView(
                        requestedTab:
                            state.uri.queryParameters[AppRoutes.chatTabQuery] ==
                                AppRoutes.chatReceivedTab
                            ? ChatInboxTab.received
                            : null,
                        onChangeRequestedTab: () => context.go(AppRoutes.chat),
                        isActive: route.uri.path == AppRoutes.chat,
                        onBack: () => context.go(AppRoutes.home),
                        demoControls: controls,
                        inquiryTarget: target,
                        onOpenRoom: (id) =>
                            context.push(AppRoutes.chatRoomOf(id)),
                      ),
                    ),
                  ),
                  routes: [
                    GoRoute(
                      path: AppRoutes.chatRoomSegment,
                      parentNavigatorKey: rootNavigator,
                      builder: (context, state) => ChatComposition(
                        builder: (context, controls, _) {
                          final roomId = state.pathParameters['roomId']!;
                          return Consumer(
                            builder: (context, ref, _) {
                              final room = ref
                                  .watch(chatRoomProvider(roomId))
                                  .value;
                              if (room?.kind == ChatRoomKind.performance) {
                                return ConcertChatRoomView(
                                  roomId: roomId,
                                  demoControls: controls,
                                  onBack: () => context.canPop()
                                      ? context.pop()
                                      : context.go(AppRoutes.chat),
                                  onLeft: () => context.go(AppRoutes.chat),
                                  onMembers: () => context.push(
                                    AppRoutes.chatMembersOf(roomId),
                                  ),
                                );
                              }
                              final postId = _positiveIdFrom(
                                room?.target.postId ?? '',
                              );
                              return InquiryChatView(
                                postDetails: controls == null && postId != null
                                    ? ref.watch(
                                        inquiryPostDetailsProvider(postId),
                                      )
                                    : null,
                                roomId: roomId,
                                onLeft: () => context.go(AppRoutes.chat),
                                demoControls: controls,
                                onBack: () => context.canPop()
                                    ? context.pop()
                                    : context.go(AppRoutes.chat),
                                onBrowseRecruitments: () =>
                                    context.go(AppRoutes.recruit),
                                onViewPost: controls != null || postId == null
                                    ? null
                                    : (_) => context.push<void>(
                                        AppRoutes.recruitDetailOf('$postId'),
                                      ),
                                onOpenConcert: controls == null
                                    ? (grant) => context.push<void>(
                                        AppRoutes.showOf(grant.concertId),
                                      )
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                      routes: [
                        // 직접 진입해도 참여자 패널 아래의 방과 뒤로가기 경로를 유지한다.
                        GoRoute(
                          path: AppRoutes.chatMembersSegment,
                          parentNavigatorKey: rootNavigator,
                          pageBuilder: (context, state) => CustomTransitionPage(
                            key: state.pageKey,
                            opaque: false,
                            barrierDismissible: true,
                            barrierColor: context.colors.materialDimmer,
                            transitionsBuilder:
                                (context, animation, secondary, child) =>
                                    SlideTransition(
                                      position: Tween(
                                        begin: const Offset(1, 0),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                            child: ChatComposition(
                              builder: (context, controls, target) =>
                                  ConcertChatRoomView(
                                    roomId: state.pathParameters['roomId']!,
                                    showParticipants: true,
                                    onBack: () => context.pop(),
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.my,
                  builder: (context, state) => MyPageView(
                    profile: MyProfileSection(
                      onEdit: () => context.push(AppRoutes.myProfileEdit),
                    ),
                    initialTab:
                        state.uri.queryParameters[AppRoutes.myTabQuery] ==
                            AppRoutes.mySavedPostsTab
                        ? MyPageTab.savedPosts
                        : MyPageTab.activity,
                    savedPosts: RecruitFavoriteListBody(
                      // 공고 상세 화면(JECT-192)이 라우트 표에 있을 때만 카드를 누를 수 있다.
                      onOpenPost:
                          hasRoutePath(
                            GoRouter.of(context).configuration,
                            AppRoutes.recruitDetail,
                          )
                          ? (postId) => context.push<void>(
                              AppRoutes.recruitDetailOf('$postId'),
                            )
                          : null,
                      onBrowse: () => context.go(AppRoutes.recruit),
                    ),
                    // Figma 내 활동 탭: 내 밴드 아래 24에 내 공연.
                    activity: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x6,
                      children: [
                        MyBandsSection(
                          onOpenBand: (id) =>
                              context.push(AppRoutes.bandOf('$id')),
                          onAddBand: () => context.push(AppRoutes.myBandStart),
                        ),
                        MyConcertsSection(
                          onOpenConcert: (id) async {
                            await context.push<void>(AppRoutes.showOf('$id'));
                          },
                          onAddConcert: () async {
                            await context.push<int>(AppRoutes.showNew);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        // 고정 하위 경로(`/shows/new`)는 이보다 먼저 등록한다. 아니면 `new`가 showId로 잡힌다.
        GoRoute(
          path: AppRoutes.showLineup,
          redirect: (_, state) => AppRoutes.lineupDestination(state.uri) == null
              ? AppRoutes.home
              : null,
          pageBuilder: (context, state) {
            final showId = state.pathParameters['showId']!;
            final concertId = int.parse(showId);
            return MaterialPage<void>(
              key: ValueKey((state.pageKey, showId)),
              child: LineupRouteScope(
                child: LineupView(
                  concertId: concertId,
                  onExit: () => _leave(context),
                  onOpenSetlist: (bandId) async {
                    await context.push<void>(
                      AppRoutes.showSetlistOf(showId, '$bandId'),
                    );
                  },
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.showSetlist,
          redirect: (_, state) {
            if (AppRoutes.lineupDestination(state.uri) == null) {
              return AppRoutes.home;
            }
            final concertId = int.parse(state.pathParameters['showId']!);
            final bandId = int.parse(state.pathParameters['bandId']!);
            return supportsSetlist(concertId, bandId)
                ? null
                : AppRoutes.showLineupOf(concertId);
          },
          pageBuilder: (context, state) {
            final concert = int.parse(state.pathParameters['showId']!);
            final band = int.parse(state.pathParameters['bandId']!);
            return MaterialPage<void>(
              key: ValueKey((state.pageKey, concert, band)),
              child: Builder(
                builder: (pageContext) => LineupRouteScope(
                  // 공연 상세는 보통 아래 공연 화면이 이미 읽어 둔 값을 함께 쓴다.
                  // 읽지 못하면 진행 중인 공연처럼 "곡 목록"으로 보인다.
                  child: Consumer(
                    builder: (_, ref, _) => SetlistView(
                      concertId: concert,
                      bandId: band,
                      concertEnded:
                          ref
                              .watch(concertDetailProvider(concert))
                              .value
                              ?.status ==
                          ConcertStatus.ended,
                      onOpenBandProfile: () => context.push<void>(
                        AppRoutes.showBandOf('$concert', '$band'),
                      ),
                      canPopRoute: !ModalRoute.of(pageContext)!.isFirst,
                      onExit: () => context.canPop()
                          ? context.pop()
                          : context.go(AppRoutes.showLineupOf(concert)),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        concertEntryRoute(usesConcertMock: env.usesConcertMock),
        concertShowRoute(
          nativeAppKey: env.kakaoNativeAppKey,
          ticketWebHost: env.ticketWebHost,
          usesConcertMock: env.usesConcertMock,
          usesChatFake: env.isDev && env.chatFakeEnabled,
        ),
        concertBandRoute(
          usesConcertMock: env.usesConcertMock,
          usesChatFake: env.isDev && env.chatFakeEnabled,
        ),
        bandProfileRoute(usesChatFake: env.isDev && env.chatFakeEnabled),
        bandEditRoute(),
        recruitPostCreateRoute(),
        // 등록(`/schedule/new`)을 상세(`/schedule/:scheduleId`)보다 먼저 맞춘다.
        scheduleWriteRoute(editing: false),
        scheduleWriteRoute(editing: true),
        scheduleDetailRoute(),
        feedPostWriteRoute(editing: false),
        feedNoticeListRoute(),
        feedPostWriteRoute(editing: true),
        // 글쓰기(`/feed/new`)·공지사항(`/feed/notices`)을 상세(`/feed/:postId`)보다 먼저 맞춘다.
        feedPostDetailRoute(),
        recruitPostEditRoute(usesConcertMock: env.usesConcertMock),
        recruitPostDetailRoute(usesConcertMock: env.usesConcertMock),
      ],
    );
    ref.onDispose(() {
      router.dispose();
      homeReselections?.dispose();
      session.dispose();
    });
    return router;
  },
  dependencies: [
    appEnvProvider,
    sessionProvider,
    chatSessionGateProvider,
    lineupRepositoryProvider,
    sessionConcertRepositoryProvider,
    ticketPageRepositoryProvider,
    ticketSettingsStoreProvider,
    myConcertsRepositoryProvider,
    myConcertsViewModelProvider,
    concertCreationRepositoryProvider,
    recruitPostListRepositoryProvider,
    notificationPermissionViewModelProvider,
  ],
);

/// 알림·푸시를 누르면 열 화면 (BE 알림 연동 가이드 3-3).
String notificationTargetPath(NotificationTarget target) =>
    switch (target.type) {
      NotificationTargetType.band => AppRoutes.bandOf('${target.id}'),
      NotificationTargetType.chatRoom => AppRoutes.chatRoomOf('${target.id}'),
      NotificationTargetType.concert => AppRoutes.showOf('${target.id}'),
      NotificationTargetType.concertFeed => AppRoutes.showOf(
        '${target.id}',
        tab: ConcertPageTab.feed.name,
      ),
      NotificationTargetType.concertSchedule => AppRoutes.showOf(
        '${target.id}',
        tab: ConcertPageTab.schedule.name,
      ),
      NotificationTargetType.concertTickets => AppRoutes.showOf(
        '${target.id}',
        tab: ConcertPageTab.tickets.name,
      ),
      NotificationTargetType.ticketApplication => AppRoutes.ticketBookingOf(
        '${target.id}',
      ),
    };
