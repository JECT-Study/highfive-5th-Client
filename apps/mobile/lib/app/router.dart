import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/models/next_step.dart';
import '../features/auth/models/session.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/auth/presentation/views/login_view.dart';
import '../features/auth/presentation/views/splash_view.dart';
import '../features/auth/presentation/views/terms_detail_view.dart';
import '../features/chat/presentation/views/chat_list_view.dart';
import '../features/chat/presentation/views/inquiry_chat_view.dart';
import '../features/chat/models/chat_room.dart';
import '../features/chat/presentation/providers/chat_providers.dart';
import '../features/chat/presentation/views/concert_chat_room_view.dart';
import '../features/chat/presentation/widgets/chat_read_boundary.dart';
import '../features/dev_gallery/presentation/views/widget_gallery_view.dart';
import '../features/home/presentation/views/home_view.dart';
import '../features/my_page/presentation/views/my_page_view.dart';
import '../features/recruitments/presentation/views/recruitment_list_view.dart';
import '../shared/theme/app_colors.dart';
import 'main_shell.dart';
import 'chat_composition.dart';
import 'providers.dart';
import 'routes.dart';

/// 로그인 전에만 머무는 화면. 로그인 상태면 홈으로 보낸다.
const _signedOutRoutes = {AppRoutes.login, AppRoutes.signup};

/// 약관 상세(`/terms/:termId`). 약관 동의 전에만 연다.
bool _isTermsDetail(String location) =>
    location.startsWith('${AppRoutes.terms}/');

/// 세션 상태에 맞는 경로. 그대로 두면 null.
///
/// - 세션을 읽는 중 → 스플래시
/// - 로그인 안 됨(복원 실패 포함) → 로그인 전 화면만, 나머지는 로그인으로
/// - 로그인 됨 + 약관 동의 전(`nextStep` terms) → 로그인 화면에 머문다. 약관 동의 시트는 로그인 화면이 띄우고,
///   약관 상세는 그 위에 쌓인다. 나머지는 로그인으로
/// - 로그인 됨 → 스플래시·로그인 전 화면·약관 상세에 있으면 홈으로
/// 프로필·밴드 시작 단계는 그 화면이 생길 때 추가한다. 그 전까지는 홈으로 간다.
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
  if (location == AppRoutes.splash ||
      _signedOutRoutes.contains(location) ||
      _isTermsDetail(location)) {
    return AppRoutes.home;
  }
  return null;
}

/// 세션 상태는 `ref.listen`으로 구독해 `refreshListenable`에 연결한다.
/// `ref.watch`로 GoRouter를 다시 만들면 내비게이션 스택이 초기화되므로 쓰지 않는다.
final routerProvider = Provider<GoRouter>((ref) {
  // flavor는 앱 실행 중 바뀌지 않으므로 read로 한 번만 읽는다.
  final isDev = ref.read(appEnvProvider).isDev;
  final session = ValueNotifier(ref.read(sessionProvider));
  final rootNavigator = GlobalKey<NavigatorState>();
  ref.listen(sessionProvider, (_, next) => session.value = next);
  // 채팅 첫 진입 전 만료도 기록한다. 구독 자체를 router 수명 동안 유지하고,
  // gate 변경으로 GoRouter나 내비게이션 스택을 다시 만들지 않는다.
  ref.listen(chatSessionGateProvider, (_, _) {}, fireImmediately: true);

  final router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: AppRoutes.splash,
    refreshListenable: session,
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
          onViewTerm: (term) => context.push(AppRoutes.termsDetailOf(term.id)),
        ),
      ),
      GoRoute(
        path: AppRoutes.termsDetail,
        // 경로는 termsDetailOf로만 만들어 숫자다. 아니면 없는 약관으로 보고 빈 화면을 보인다.
        builder: (context, state) => TermsDetailView(
          termId: int.tryParse(state.pathParameters['termId']!) ?? -1,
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
                builder: (context, state) => const HomeView(),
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
                builder: (context, state) => ValueListenableBuilder(
                  // IndexedStack은 화면·구독을 유지하므로 실제 경로 복귀를 전달한다.
                  valueListenable: GoRouter.of(context)
                      .routeInformationProvider,
                  builder: (context, route, _) => ChatComposition(
                    builder: (context, controls, target) => ChatListView(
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
                        final onPost = ref.read(chatPostNavigationProvider);
                        final onConcert = ref.read(
                          chatConcertNavigationProvider,
                        );
                        final roomId = state.pathParameters['roomId']!;
                        return Consumer(
                          builder: (context, ref, _) {
                            final room = ref.watch(chatRoomProvider(roomId));
                            if (room.value?.kind == ChatRoomKind.performance) {
                              return ConcertChatRoomView(
                                roomId: roomId,
                                demoControls: controls,
                                onBack: () => context.go(AppRoutes.chat),
                                onMembers: () => context.push(
                                  AppRoutes.chatMembersOf(roomId),
                                ),
                              );
                            }
                            return ChatReadBoundary(
                              roomId: roomId,
                              child: InquiryChatView(
                                roomId: roomId,
                                demoControls: controls,
                                onBack: () => context.go(AppRoutes.chat),
                                onBrowseRecruitments: () =>
                                    context.go(AppRoutes.recruit),
                                onViewPost: onPost == null
                                    ? null
                                    : (target) => onPost(context, target),
                                onOpenConcert: onConcert == null
                                    ? null
                                    : (grant) => onConcert(context, grant),
                              ),
                            );
                          },
                        );
                      },
                    ),
                    routes: [
                      // 방 경로의 하위라 직접 링크에서도 방 화면이 아래에 쌓인다.
                      // 닫으면 같은 방으로 pop해 초안·스크롤을 유지한다.
                      GoRoute(
                        path: AppRoutes.chatMembersSegment,
                        parentNavigatorKey: rootNavigator,
                        // Figma 1332:4123: 방 위에 dim과 오른쪽 패널을 띄운다.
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
                  onSignOut: () async {
                    ref.read(chatSessionGateProvider.notifier).close();
                    await ref.read(sessionProvider.notifier).logout();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});
