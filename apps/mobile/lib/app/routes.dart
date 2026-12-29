/// 경로 문자열은 여기서만 정의한다. View는 자기 경로를 모른다.
/// 아무것도 import하지 않는 상수 파일이다. 화면 연결(`GoRoute`)은 `router.dart`.
/// 전체 지도와 Figma 화면 대응은 `docs/mobile-architecture.md` 11절.
/// 상수는 미리 합의해 두고, `GoRoute`는 그 화면을 만들 때 `router.dart`에 등록한다.
/// `:id`가 있는 경로는 상수(GoRoute용)와 함수(이동용)를 같이 둔다.
abstract final class AppRoutes {
  // 앱 시작: 저장된 세션을 읽는 동안만 보인다
  static const splash = '/splash';

  /// 화면이 없는 주소. iOS가 가끔 `/`로 열고, 쌓인 화면을 모두 닫아도 `/`가 된다. 홈으로 보낸다.
  static const root = '/';

  // 인증·온보딩 (로그인 전)
  static const login = '/login';
  static const terms = '/terms';
  // 약관 상세. 로그인 화면의 약관 동의 시트 위에 쌓는다 (push).
  static const termsDetail = '/terms/:termId';
  static String termsDetailOf(int termId) => '/terms/$termId';
  static const signup = '/signup';
  static const onboardingProfile = '/onboarding/profile';
  // 프로필 사진. 프로필 정보 입력 위에 쌓는다 (push).
  static const onboardingProfilePhoto = '/onboarding/profile/photo';
  // 밴드 시작: 새 밴드 만들기·코드로 합류하기 고르기.
  static const onboardingBand = '/onboarding/band';
  // 새 밴드 만들기 1(이름·장르·연주 기간). 밴드 시작 위에 쌓는다 (push).
  static const onboardingBandNew = '/onboarding/band/new';
  // 새 밴드 만들기 2(포지션·지역·소개). 1 위에 쌓는다 (push).
  static const onboardingBandNewDetails = '/onboarding/band/new/details';
  // 새 밴드 사진. 2 위에 쌓고 여기서 만든다 (push).
  static const onboardingBandNewPhoto = '/onboarding/band/new/details/photo';
  static const onboardingBandJoin = '/onboarding/band/join';

  // 초대 URL은 공유와 수신이 같은 경로를 쓴다. 가입 요청은 확인 화면에서만 한다.
  static const bandInvite = '/invite/:code';
  static const _invitePrefix = '/invite/';
  static final _inviteCode = RegExp(r'^[A-Za-z0-9]{4}$');

  static Uri? bandInviteUri(String host, String code) =>
      _inviteCode.hasMatch(code)
      ? Uri.https(host, '$_invitePrefix${code.toUpperCase()}')
      : null;

  /// 플랫폼에서 받은 HTTPS 주소, 웹의 앱 열기 버튼, 앱 내부 경로만 인정한다.
  /// 추적용 쿼리와 프래그먼트는 인증 복원이나 API 요청에 넘기지 않는다.
  static String? bandInviteDestination(Uri uri, String host) {
    if (uri.userInfo.isNotEmpty || uri.hasPort) return null;
    if (uri.hasScheme || uri.hasAuthority) {
      final web = uri.scheme == 'https' && uri.host == host;
      final app = uri.scheme == 'highfive' && uri.host == 'app';
      if (!web && !app) return null;
    }
    if (!uri.path.startsWith(_invitePrefix)) return null;
    final code = uri.path.substring(_invitePrefix.length);
    return _inviteCode.hasMatch(code)
        ? '$_invitePrefix${code.toUpperCase()}'
        : null;
  }

  static bool isBandInvite(Uri uri) =>
      uri.scheme == 'highfive' || uri.pathSegments.firstOrNull == 'invite';

  // 하단 탭
  static const home = '/home';
  static const recruit = '/recruit';
  static const chat = '/chat';
  static const my = '/my';

  /// 마이페이지를 `저장한 공고` 탭으로 연다 (팀 모집 탭의 저장 아이콘).
  static const myTabQuery = 'tab';
  static const mySavedPostsTab = 'saved';
  static const mySavedPosts = '$my?$myTabQuery=$mySavedPostsTab';

  // 팀 모집
  static const recruitSearch = '/recruit/search';

  /// [recruit] 아래 붙는 검색 화면 경로 조각.
  static const recruitSearchSegment = 'search';
  static const recruitNew = '/recruit/new';
  static const recruitDetail = '/recruit/:postId';
  static String recruitDetailOf(String postId) => '/recruit/$postId';

  // 채팅
  static const chatTabQuery = 'tab';
  static const chatReceivedTab = 'received';
  static const chatReceived = '$chat?$chatTabQuery=$chatReceivedTab';
  static const chatRoom = '/chat/:roomId';
  static const chatRoomSegment = ':roomId';
  static String chatRoomOf(String roomId) =>
      '/chat/${Uri.encodeComponent(roomId)}';
  static const chatMembers = '/chat/:roomId/members';
  static const chatMembersSegment = 'members';
  static String chatMembersOf(String roomId) =>
      '/chat/${Uri.encodeComponent(roomId)}/members';

  // 마이·설정·알림
  // 마이페이지 "수정하기": 온보딩 프로필 정보 → 사진 화면을 수정용으로 연다.
  static const myProfileEdit = '/my/profile/edit';
  static const myProfileEditPhoto = '/my/profile/edit/photo';
  static const myProfileEditPhotoSegment = 'photo';
  // 마이페이지 내 밴드 "+": 온보딩 밴드 시작(만들기·코드로 합류하기) 화면들을 온보딩 밖에서 연다.
  // 끝나면 마이페이지로 돌아온다. 밴드 정보 1 → 2 → 사진을 차례로 쌓는다 (push).
  static const myBandStart = '/my/bands/start';
  static const myBandNew = '/my/bands/start/new';
  static const myBandNewDetails = '/my/bands/start/new/details';
  static const myBandNewPhoto = '/my/bands/start/new/details/photo';
  static const settings = '/settings';
  // 설정 > 이용약관·개인정보 처리방침. :code는 약관 종류 (SERVICE·PRIVACY).
  static const settingsTerm = '/settings/terms/:code';
  static const settingsTermSegment = 'terms/:code';
  static String settingsTermOf(String code) => '/settings/terms/$code';
  // 설정 > 문의하기: 운영자 전화·오픈채팅.
  static const settingsContact = '/settings/contact';
  static const settingsContactSegment = 'contact';
  static const notifications = '/notifications';
  // 티켓 취소·환불 알림. 신청 ID로 공연을 찾아 그 공연의 티켓 관리 탭으로 바꾼다.
  static const ticketBooking = '/tickets/bookings/:bookingId';
  static String ticketBookingOf(String bookingId) =>
      '/tickets/bookings/$bookingId';

  /// 관객 웹의 routes.ticketPage와 동일한 공개 신청 경로다.
  /// 응답 값을 URL 전체로 열지 않고, 유효한 단일 경로 조각만 허용한다.
  static Uri? ticketApplicationUri(String host, String slug) {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(slug)) return null;
    return Uri.https(host, '/t/$slug');
  }

  // 합동공연
  static const showNew = '/shows/new';
  static const venueSearchSegment = 'place';
  static const showNewPlace = '$showNew/$venueSearchSegment';
  static const venueConfirmSegment = 'confirm';
  static const showNewPlaceConfirm = '$showNewPlace/$venueConfirmSegment';
  static const show = '/shows/:showId';
  static const showTabQuery = 'tab';

  /// [tab]은 `ConcertPageTab`의 이름. 없으면 정보 탭이다.
  static String showOf(String showId, {String? tab}) =>
      '/shows/$showId${tab == null ? '' : '?$showTabQuery=$tab'}';
  static const showEdit = '/shows/:showId/edit';
  static String showEditOf(String showId) => '/shows/$showId/edit';
  static String showEditPlaceOf(String showId) =>
      '${showEditOf(showId)}/$venueSearchSegment';
  static String venueConfirmOf(String searchPath) =>
      '$searchPath/$venueConfirmSegment';
  // 공연 페이지에서 쓰는 모집 공고 (공연당 하나).
  static const showRecruitNew = '/shows/:showId/recruit/new';
  static String showRecruitNewOf(String showId) => '/shows/$showId/recruit/new';
  static const showRecruitEdit = '/shows/:showId/recruit/:postId/edit';
  static String showRecruitEditOf(String showId, String postId) =>
      '/shows/$showId/recruit/$postId/edit';
  static const showFeedNew = '/shows/:showId/feed/new';
  static String showFeedNewOf(String showId) => '/shows/$showId/feed/new';
  // 공지사항 전체. `:postId`보다 먼저 등록한다.
  static const showFeedNotices = '/shows/:showId/feed/notices';
  static String showFeedNoticesOf(String showId) =>
      '/shows/$showId/feed/notices';
  static const showFeedPostEdit = '/shows/:showId/feed/:postId/edit';
  static String showFeedPostEditOf(String showId, String postId) =>
      '/shows/$showId/feed/$postId/edit';
  static const showFeedPost = '/shows/:showId/feed/:postId';
  static String showFeedPostOf(String showId, String postId) =>
      '/shows/$showId/feed/$postId';
  static const showScheduleNew = '/shows/:showId/schedule/new';
  static String showScheduleNewOf(String showId) =>
      '/shows/$showId/schedule/new';
  static const showScheduleEdit = '/shows/:showId/schedule/:scheduleId/edit';
  static String showScheduleEditOf(String showId, String scheduleId) =>
      '/shows/$showId/schedule/$scheduleId/edit';
  static const showSchedule = '/shows/:showId/schedule/:scheduleId';
  static String showScheduleOf(String showId, String scheduleId) =>
      '/shows/$showId/schedule/$scheduleId';
  static const showSetlist = '/shows/:showId/setlist/:bandId';
  static const showLineup = '/shows/:showId/lineup';
  static String showLineupOf(int concertId) => '/shows/$concertId/lineup';
  static String showSetlistOf(String showId, String bandId) =>
      '/shows/$showId/setlist/$bandId';
  // 정보 탭 참여 밴드에서 여는 밴드 프로필 (읽기 전용). 밴드 기능의 /bands/:bandId 화면이 생기면 그쪽으로 옮긴다.
  static const showBand = '/shows/:showId/bands/:bandId';
  static String showBandOf(String showId, String bandId) =>
      '/shows/$showId/bands/$bandId';
  static const showRoles = '/shows/:showId/roles';

  /// 로그인 뒤 복원하는 대상은 양의 십진 정수 ID의 내부 라인업 경로뿐이다.
  static String? lineupDestination(Uri uri) {
    if (uri.hasScheme || uri.hasAuthority) return null;
    final parts = uri.pathSegments;
    if (parts.length < 3 || parts.first != 'shows') return null;
    int? id(String text) =>
        RegExp(r'^[1-9][0-9]*$').hasMatch(text) ? int.tryParse(text) : null;
    final concert = id(parts[1]);
    if (concert == null) return null;
    if (parts.length == 3 && parts[2] == 'lineup') return showLineupOf(concert);
    if (parts.length == 4 && parts[2] == 'setlist' && id(parts[3]) != null) {
      return showSetlistOf('$concert', parts[3]);
    }
    return null;
  }

  static String showRolesOf(String showId) => '/shows/$showId/roles';
  static const showEntry = '/shows/:showId/entry';
  static String showEntryOf(String showId) => '/shows/$showId/entry';
  static const showEntrySearch = '/shows/:showId/entry/search';
  static String showEntrySearchOf(String showId) =>
      '/shows/$showId/entry/search';

  // 밴드
  static const band = '/bands/:bandId';
  static String bandOf(String bandId) => '/bands/$bandId';
  static const bandEdit = '/bands/:bandId/edit';
  static String bandEditOf(String bandId) => '/bands/$bandId/edit';
  static const bandMembers = '/bands/:bandId/members';
  static String bandMembersOf(String bandId) => '/bands/$bandId/members';

  // dev 빌드 전용 (prod 라우터에는 등록하지 않는다)
  static const devWidgets = '/dev/widgets';
  static const devVenueMap = '/dev/venue-map';
  static const devTicketPage = '/dev/ticket-page';
  static const devEntry = '/dev/entry';
  static const devHome = '/dev/home';
}
