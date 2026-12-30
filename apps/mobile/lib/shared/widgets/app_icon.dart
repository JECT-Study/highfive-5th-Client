import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Figma Icon 컴포넌트 (`와이어프레임 New/컴포넌트` → Icon → IconList24 · IconList20 등).
/// 파일은 `assets/icons/`. 주석은 Figma 레이어 이름이다. 이름 뒤 숫자(add20)는 20 크기 목록의 아이콘.
/// 새 아이콘은 Figma에서 SVG로 내보내 아이콘 틀(24·16 등) 안 위치 그대로 옮겨 추가한다.
enum AppIcons {
  home('assets/icons/home.svg'), // Icon: home
  search('assets/icons/search.svg'), // search
  message('assets/icons/message.svg'), // message
  my('assets/icons/my.svg'), // Icon:my
  navHome(
    'assets/icons/nav_home.svg',
  ), // 하단 탭 홈 (Figma icon_house_line 3283:97879)
  navSearch(
    'assets/icons/nav_search.svg',
  ), // 하단 탭 팀 모집 (icon_magnifyingglass_line)
  navChat('assets/icons/nav_chat.svg'), // 하단 탭 채팅 (icon_chat_line)
  navMy('assets/icons/nav_my.svg'), // 하단 탭 마이 페이지 (icon_person_line)
  chevronDown('assets/icons/chevron_down.svg'), // Dropdown (18)
  check('assets/icons/check.svg'), // Checkbox 안의 체크 (14)
  location('assets/icons/location.svg'), // 위치 핀 (LocationList)
  exclamation(
    'assets/icons/exclamation.svg',
  ), // emojione-v1:white-exclamation-mark
  infoFilled('assets/icons/info_filled.svg'), // 공연 채팅 Notice의 PrefixIcon
  alertFilled(
    'assets/icons/alert_filled.svg',
  ), // 경고 Notice의 PrefixIcon (금지어, Figma 3104:59109)
  trashBin('assets/icons/trash_bin.svg'), // Icon: trash-bin-outline
  sendFill('assets/icons/send_fill.svg'), // Send
  personOut('assets/icons/person_out.svg'), // Icon:personOut
  personSetting('assets/icons/person_setting.svg'), // Icon:person
  more('assets/icons/more.svg'), // more
  moreHorizontal(
    'assets/icons/more_horizontal.svg',
  ), // 가로 더보기 (팀원 메뉴, Figma 3104:50867)
  concertMore('assets/icons/concert_more.svg'), // 공연방 상단의 세로 더보기
  close('assets/icons/close.svg'), // Cancle
  send('assets/icons/send.svg'), // Icon:send
  settings('assets/icons/settings.svg'), // icons:settings
  bell('assets/icons/bell.svg'), // Icon:bell (홈 상단·알림 비어있음 43.2·알림 허용 팝업)
  bellSlash('assets/icons/bell_slash.svg'),
  report('assets/icons/report.svg'),
  prohibition('assets/icons/prohibition.svg'),
  arrowBack('assets/icons/arrow_back.svg'), // arrow
  ticket('assets/icons/ticket.svg'), // ticket
  noTicket('assets/icons/no_ticket.svg'), // noticket (24)
  add('assets/icons/add.svg'), // add24
  share('assets/icons/share.svg'), // share
  play('assets/icons/play.svg'), // play (Weight=Fill, 영상 썸네일)
  closeCircle(
    'assets/icons/close_circle.svg',
    keepsOwnColors: true,
  ), // close (20)
  checkCircle(
    'assets/icons/check_circle.svg',
    keepsOwnColors: true,
  ), // check (20)
  entryCheckCircle(
    'assets/icons/entry_check_circle.svg',
    keepsOwnColors: true,
  ), // 현장 입장 완료 알림 · 밝은 check (20)
  add20('assets/icons/add_20.svg'), // add20 (20)
  deleteFill('assets/icons/delete_fill.svg'), // DeleteFill (20)
  megaphone('assets/icons/megaphone.svg'), // Megaphone (20)
  trash('assets/icons/trash.svg'), // Trash (20)
  write('assets/icons/write.svg'), // Write (20)
  pin('assets/icons/pin.svg'), // Pin (20)
  bookmark('assets/icons/bookmark.svg'), // Icon:bookmark (20, 켜짐·꺼짐은 색으로)
  bookmarkLine(
    'assets/icons/bookmark_line.svg',
  ), // IconBookmark Weight=Line (20, 공고 상세 찜 꺼짐)
  lock('assets/icons/lock.svg'), // Icon: lock
  chevronLeft('assets/icons/chevron_left.svg'), // Icon:arrow (16)
  camera('assets/icons/camera.svg'), // Camera (20, 프로필 사진 고르기)
  checkCircleLarge('assets/icons/check_circle_large.svg'), // Icon60Check (60)
  filter('assets/icons/filter.svg'), // filter (20, 목록 위 전체 필터 버튼)
  emptyNoWifi('assets/icons/empty_no_wifi.svg'), // clarity:no-wifi-solid (64)
  emptyMenuSearch(
    'assets/icons/empty_menu_search.svg',
  ), // boxicons:menu-search (64)
  emptySearchX('assets/icons/empty_search_x.svg'), // boxicons:search-x (64)
  emptyBookmark(
    'assets/icons/empty_bookmark.svg',
  ), // Icon:bookmark (64, 저장한 공고 없음)
  heart('assets/icons/heart.svg'), // 피드 카드 하트 (18, 꺼짐)
  heartFill('assets/icons/heart_fill.svg'), // 피드 카드 하트 (18, 눌림)
  comment('assets/icons/comment.svg'), // 피드 카드 댓글 (16)
  link('assets/icons/link.svg'), // 피드 글쓰기 링크 첨부 (16)
  clip('assets/icons/clip.svg'), // 피드 글쓰기 파일 첨부 (16)
  enter('assets/icons/enter.svg'), // enter Weight=Fill (24 안의 18 벡터)
  qr('assets/icons/qr.svg'), // QR Weight=Fill (24)
  calendar('assets/icons/calendar.svg'), // calendar Weight=Line (24)
  checkDouble('assets/icons/check_double.svg'), // andrsrxn:check-double (24)
  menu('assets/icons/menu.svg'), // menu Weight=Fill (24, 셋리스트 순서 손잡이)
  ban('assets/icons/ban.svg'), // ban Weight=Fill (24, 셋리스트 곡 빼기)
  image('assets/icons/image.svg'), // InputImg의 사진 아이콘 (24)
  copy16('assets/icons/copy_16.svg'), // copy (16)
  add16('assets/icons/add_16.svg'), // add16 (16)
  minus16('assets/icons/minus_16.svg'), // Minus16 (16)
  timer('assets/icons/timer.svg'); // ep:timer (14, 입금 확인 자동 취소 안내)

  const AppIcons(this.asset, {this.keepsOwnColors = false});

  final String asset;

  /// 두 가지 색으로 그려진 아이콘(검은 원 + 흰 표시). 한 색으로 칠하면 모양이 사라지므로 원래 색 그대로 그린다.
  final bool keepsOwnColors;
}

/// SVG 아이콘. 색은 [color], 없으면 주변 `IconTheme` 색으로 칠한다(선·면 모두).
/// [AppIcons.keepsOwnColors]인 아이콘은 칠하지 않는다.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 24, this.color});

  final AppIcons icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = icon.keepsOwnColors
        ? null
        : color ?? IconTheme.of(context).color;
    return SvgPicture.asset(
      icon.asset,
      width: size,
      height: size,
      colorFilter: tint == null
          ? null
          : ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
}
