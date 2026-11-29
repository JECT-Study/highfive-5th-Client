import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/models/next_step.dart';
import '../features/auth/models/session.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/auth/presentation/views/login_view.dart';
import '../features/auth/presentation/views/profile_info_view.dart';
import '../features/auth/presentation/views/profile_photo_view.dart';
import '../features/auth/presentation/views/splash_view.dart';
import '../features/auth/presentation/views/terms_detail_view.dart';
import '../features/bands/presentation/providers/band_profile_providers.dart';
import '../features/bands/presentation/views/band_basics_view.dart';
import '../features/bands/presentation/views/band_details_view.dart';
import '../features/bands/presentation/views/band_edit_view.dart';
import '../features/bands/presentation/views/band_photo_view.dart';
import '../features/bands/presentation/views/band_profile_view.dart';
import '../features/bands/presentation/views/band_start_view.dart';
import '../features/bands/presentation/widgets/my_bands_section.dart';
import '../features/chat/presentation/views/chat_list_view.dart';
import '../features/dev_gallery/presentation/views/widget_gallery_view.dart';
import '../features/home/presentation/views/home_view.dart';
import '../features/my_page/presentation/views/my_page_view.dart';
import '../features/performances/models/host_band.dart';
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../features/performances/presentation/view_models/my_concerts_view_model.dart';
import '../features/performances/presentation/views/concert_band_profile_view.dart';
import '../features/performances/presentation/views/concert_detail_view.dart';
import '../features/performances/presentation/views/concert_edit_view.dart';
import '../features/performances/presentation/views/my_concerts_section.dart';
import '../features/recruitments/presentation/views/recruitment_list_view.dart';
import '../shared/theme/app_spacing.dart';
import 'concert_creation_entry.dart';
import 'main_shell.dart';
import 'providers.dart';
import 'routes.dart';

/// 로그인 전에만 머무는 화면. 로그인 상태면 홈으로 보낸다.
const _signedOutRoutes = {AppRoutes.login, AppRoutes.signup};

/// 약관 상세(`/terms/:termId`). 약관 동의 전에만 연다.
bool _isTermsDetail(String location) =>
    location.startsWith('${AppRoutes.terms}/');

/// 온보딩 개인 프로필 두 화면. 프로필을 만들기 전(`nextStep` profile)에만 연다.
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

/// 세션 상태에 맞는 경로. 그대로 두면 null.
///
/// - 세션을 읽는 중 → 스플래시
/// - 로그인 안 됨(복원 실패 포함) → 로그인 전 화면만, 나머지는 로그인으로
/// - 로그인 됨 + 약관 동의 전(`nextStep` terms) → 로그인 화면에 머문다. 약관 동의 시트는 로그인 화면이 띄우고,
///   약관 상세는 그 위에 쌓인다. 나머지는 로그인으로
/// - 로그인 됨 + 프로필 만들기 전(`nextStep` profile) → 프로필 정보·사진 화면만, 나머지는 프로필 정보로
/// - 로그인 됨 + 속한 밴드가 없음(`nextStep` bandStart) → 밴드 시작·새 밴드 화면만, 나머지는 밴드 시작으로
///   (프로필을 저장하면 세션이 바뀌어 사진 화면에서 밴드 시작으로 간다)
/// - 로그인 됨 → 스플래시·로그인 전 화면·약관 상세·프로필·밴드 시작 화면에 있으면 홈으로
///   (밴드를 만들고 방 코드 팝업을 닫으면 세션이 바뀌어 홈으로 간다)
String? sessionRedirect(AsyncValue<Session?> session, String location) {
  // dev 위젯 모음은 로그인과 상관없이 연다 (dev flavor 라우터에만 등록된다).
  if (location == AppRoutes.devWidgets) return null;
  if (session.isLoading && !session.hasValue && !session.hasError) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }
  final signedIn = session.hasValue && session.value != null;
  if (!signedIn) {
    return _signedOutRoutes.contains(location) ? null : AppRoutes.login;
  }
  if (session.value!.nextStep == NextStep.terms) {
    return location == AppRoutes.login || _isTermsDetail(location)
        ? null
        : AppRoutes.login;
  }
  if (session.value!.nextStep == NextStep.profile) {
    return _profileRoutes.contains(location)
        ? null
        : AppRoutes.onboardingProfile;
  }
  if (session.value!.nextStep == NextStep.bandStart) {
    return _bandStartRoutes.contains(location)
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

/// 공연 페이지(`/shows/:showId`). 하단 탭 밖에 등록해 탭 바 없이 전체 화면으로 연다 (Figma 정보탭).
/// 정보 수정은 수정 화면(`AppRoutes.showEdit`)이 같은 라우트 표에 있을 때만 그 화면으로 push한다.
/// 스택에 이전 화면이 없으면(`go`로 바로 연 경우 등) 상단 버튼과 시스템 뒤로 가기 모두 홈으로 간다.
GoRoute concertShowRoute() => GoRoute(
  path: AppRoutes.show,
  builder: (context, state) {
    final showId = state.pathParameters['showId']!;
    final canEdit = hasRoutePath(
      GoRouter.of(context).configuration,
      AppRoutes.showEdit,
    );
    void goHome() => context.go(AppRoutes.home);
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goHome();
      },
      child: ConcertDetailView(
        concertId: _positiveIdFrom(showId),
        onBack: () => context.canPop() ? context.pop() : goHome(),
        onDeleted: goHome,
        onEdit: canEdit
            ? () => context.push(AppRoutes.showEditOf(showId))
            : null,
        onBandTap:
            hasRoutePath(GoRouter.of(context).configuration, AppRoutes.showBand)
            ? (bandId) => context.push(AppRoutes.showBandOf(showId, '$bandId'))
            : null,
      ),
    );
  },
);

/// 참여 밴드에서 push하는 읽기 전용 프로필. 직접 연 주소도 닫으면 공연 정보로 돌아간다.
GoRoute concertBandRoute() => GoRoute(
  path: AppRoutes.showBand,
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
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) close();
      },
      child: ConcertBandProfileView(
        concertId: concertId,
        bandId: _positiveIdFrom(state.pathParameters['bandId']!),
        onClose: close,
      ),
    );
  },
);

/// 밴드 프로필(`/bands/:bandId`, 기능명세서 6). 하단 탭 밖에 등록해 어느 화면에서든 push로 연다.
/// 공연 카드를 누르면 공연 페이지를 그 위에 쌓는다.
/// 스택에 이전 화면이 없으면(`go`로 바로 연 경우 등) 닫기와 시스템 뒤로 가기 모두 홈으로 간다.
GoRoute bandProfileRoute() => GoRoute(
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
    ),
  ),
);

/// 마이페이지 내 밴드가 비었을 때 여는 새 밴드 만들기(`/bands/new`…)와 코드로 합류하기(`/bands/join`).
/// 기능명세서 49. 온보딩과 같은 화면을 쓰고 단계 표시만 뺀다.
/// 만들거나 합류하면 마이페이지로 돌아가 내 밴드를 다시 읽는다. 세션의 nextStep은 이미 홈이라 바꾸지 않는다.
List<GoRoute> myBandStartRoutes(Ref ref) {
  void done(BuildContext context) {
    ref.invalidate(myBandsProvider);
    context.go(AppRoutes.my);
  }

  return [
    GoRoute(
      path: AppRoutes.bandNew,
      builder: (context, state) => BandBasicsView(
        onBack: () => _leave(context),
        onNext: () => context.push(AppRoutes.bandNewDetails),
        showSteps: false,
      ),
      routes: [
        GoRoute(
          path: 'details',
          builder: (context, state) => BandDetailsView(
            onBack: () => context.pop(),
            onNext: () => context.push(AppRoutes.bandNewPhoto),
            showSteps: false,
          ),
          routes: [
            GoRoute(
              path: 'photo',
              builder: (context, state) => BandPhotoView(
                onBack: () => context.pop(),
                // 사진·정보 2를 닫고 정보 1로 돌아가 이름을 다시 확인한다.
                onNameTaken: () => context
                  ..pop()
                  ..pop(),
                onCreated: (_) => done(context),
                showSteps: false,
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.bandJoin,
      builder: (context, state) => BandStartView(
        onCreate: () => context.push(AppRoutes.bandNew),
        onJoined: () => done(context),
        onBack: () => _leave(context),
        showSteps: false,
      ),
    ),
  ];
}

/// 밴드 프로필 수정(`/bands/:bandId/edit`, 기능명세서 50). 프로필의 "프로필 수정하기"가 push한다.
/// 잘못된 주소는 없는 밴드(-1)로 보고 화면이 "수정할 수 없음"을 보인다.
GoRoute bandEditRoute() => GoRoute(
  path: AppRoutes.bandEdit,
  builder: (context, state) => BandEditView(
    bandId: _positiveIdFrom(state.pathParameters['bandId']!) ?? -1,
    onClose: () => _leave(context),
    onSaved: () => _leave(context, true),
  ),
);

/// 쌓인 화면이면 닫고, 바로 들어온 화면이면 홈으로 간다.
void _leave(BuildContext context, [Object? result]) =>
    context.canPop() ? context.pop(result) : context.go(AppRoutes.home);

/// 세션 상태는 `ref.listen`으로 구독해 `refreshListenable`에 연결한다.
/// `ref.watch`로 GoRouter를 다시 만들면 내비게이션 스택이 초기화되므로 쓰지 않는다.
final routerProvider = Provider<GoRouter>(
  (ref) {
    // flavor는 앱 실행 중 바뀌지 않으므로 read로 한 번만 읽는다.
    final isDev = ref.read(appEnvProvider).isDev;
    final session = ValueNotifier(ref.read(sessionProvider));
    ref.listen(sessionProvider, (previous, next) {
      if (next.hasValue &&
          previous?.value?.accessToken != next.value?.accessToken) {
        ref.invalidate(myConcertsViewModelProvider);
        ref.invalidate(myConcertsRepositoryProvider);
        // 이전 계정의 내 밴드 목록을 남기지 않는다.
        ref.invalidate(myBandsProvider);
      }
      if (next is AsyncData<Session?> &&
          next.value == null &&
          ref.exists(concertCreationRepositoryProvider)) {
        ref.read(concertCreationRepositoryProvider).clearLocalPreviews();
      }
      session.value = next;
    });

    final router = GoRouter(
      initialLocation: AppRoutes.splash,
      refreshListenable: session,
      observers: [concertEditRouteObserver],
      redirect: (context, state) =>
          sessionRedirect(session.value, state.matchedLocation),
      routes: [
        if (isDev)
          GoRoute(
            path: AppRoutes.devWidgets,
            builder: (context, state) => WidgetGalleryView(
              initialFolder: state.uri.queryParameters['folder'],
            ),
          ),
        GoRoute(
          path: AppRoutes.splash,
          builder: (context, state) => const SplashView(),
        ),
        GoRoute(
          path: AppRoutes.login,
          // push: 약관 상세를 로그인 화면·약관 동의 시트 위에 쌓아 뒤로 가면 시트로 돌아온다.
          builder: (context, state) => LoginView(
            onViewTerm: (term) =>
                context.push(AppRoutes.termsDetailOf(term.id)),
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
          ),
          routes: [
            GoRoute(
              path: 'photo',
              builder: (context, state) =>
                  ProfilePhotoView(onBack: () => context.pop()),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.onboardingBand,
          // push: 새 밴드 화면들을 차례로 쌓아 모두 같은 입력(BandCreateViewModel)을 본다.
          builder: (context, state) => BandStartView(
            onCreate: () => context.push(AppRoutes.onboardingBandNew),
            // 밴드에 합류했다: 생성과 같이 다음은 홈이다 (docs/api/band-join.md).
            // 세션이 바뀌면 redirect가 홈으로 옮긴다.
            onJoined: () => ref
                .read(sessionProvider.notifier)
                .updateNextStep(NextStep.home),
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
                        // 사진·정보 2를 닫고 정보 1로 돌아가 이름을 다시 확인한다.
                        onNameTaken: () =>
                            context.go(AppRoutes.onboardingBandNew),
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
          // extra가 없으면 밴드 선택부터 연다. JECT-154도 같은 주소만 push한다.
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
              // 공연 페이지 연결 전까지 만든 ID를 호출자에게 돌려준다.
              onCreated: (concertId) => _leave(context, concertId),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.showEdit,
          builder: (context, state) => ConcertEditView(
            concertId:
                int.tryParse(state.pathParameters['showId']!, radix: 10) ?? -1,
            onClose: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
            onSaved: () => context.canPop()
                ? context.pop(true)
                : context.go(AppRoutes.home),
          ),
        ),
        // 하단 탭. 탭마다 스택을 따로 유지한다. 순서 = MainShell의 탭 순서.
        // 탭 안에서 이어지는 화면(예: /recruit/:postId)은 해당 branch의 routes 아래에 붙인다.
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              MainShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.home,
                  builder: (context, state) => HomeView(
                    onCreateConcert: () => context.push(AppRoutes.showNew),
                    onFindRecruitments: () => context.go(AppRoutes.recruit),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.recruit,
                  builder: (context, state) => const RecruitmentListView(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.chat,
                  builder: (context, state) => const ChatListView(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.my,
                  builder: (context, state) => MyPageView(
                    onSignOut: () =>
                        ref.read(sessionProvider.notifier).logout(),
                    // Figma 내 활동 탭: 내 밴드 아래 24에 내 공연.
                    activity: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x6,
                      children: [
                        MyBandsSection(
                          onOpenBand: (id) =>
                              context.push(AppRoutes.bandOf('$id')),
                          onCreateBand: () => context.push(AppRoutes.bandNew),
                          onJoinBand: () => context.push(AppRoutes.bandJoin),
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
        concertShowRoute(),
        concertBandRoute(),
        ...myBandStartRoutes(ref),
        bandProfileRoute(),
        bandEditRoute(),
      ],
    );
    ref.onDispose(() {
      router.dispose();
      session.dispose();
    });
    return router;
  },
  dependencies: [
    appEnvProvider,
    sessionProvider,
    myConcertsRepositoryProvider,
    myConcertsViewModelProvider,
    concertCreationRepositoryProvider,
  ],
);
