import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/routes.dart';

/// `:name` 자리를 값으로 바꾼다. GoRoute가 경로를 맞추는 방식과 같다.
String fill(String pattern, Map<String, String> params) =>
    pattern.replaceAllMapped(RegExp(r':(\w+)'), (m) => params[m[1]]!);

void main() {
  test('앱과 웹은 동일한 방 코드를 사용하고 외부 도메인·비정상 경로를 거른다', () {
    const host = 'dev-ticket.highfive-app.link';
    String? parse(String value) =>
        AppRoutes.bandInviteDestination(Uri.parse(value), host);
    for (final flavor in Flavor.values) {
      final env = AppEnv.forFlavorName(flavor.name);
      expect(
        AppRoutes.bandInviteUri(env.ticketWebHost, '4z4f').toString(),
        'https://$host/invite/4Z4F',
      );
    }
    for (final prefix in ['', 'https://$host', 'highfive://app']) {
      expect(parse('$prefix/invite/4z4f?from=share#section'), '/invite/4Z4F');
    }
    for (final code in ['', '123', '12345', 'AB_C', 'ㄱ123', 'AB/C', 'AB12/']) {
      expect(AppRoutes.bandInviteUri(host, code), isNull);
      expect(parse('/invite/$code'), isNull);
    }
    for (final prefix in [
      'http://$host',
      'https://bad.test',
      '//$host',
      'https://user@$host',
      'https://$host:8080',
      'highfive://other',
    ]) {
      expect(parse('$prefix/invite/4Z4F'), isNull);
    }
    expect(parse('/t/ABCD'), isNull);
  });

  test('티켓 링크는 웹 신청 페이지와 같은 경로를 쓰고 공연별 slug만 바뀐다', () {
    for (final flavor in Flavor.values) {
      final env = AppEnv.forFlavorName(flavor.name);
      Uri? link(String slug) =>
          AppRoutes.ticketApplicationUri(env.ticketWebHost, slug);
      for (final slug in [
        'show-1',
        'another_show',
        '0123456789abcdef0123456789abcdef',
      ]) {
        expect(
          link(slug).toString(),
          'https://dev-ticket.highfive-app.link/t/$slug',
        );
      }
      for (final slug in [
        '',
        ' ',
        '.',
        '..',
        'a/b',
        '/foo',
        '%2F',
        '?q=1',
        '#f',
        'https://other.test',
      ]) {
        expect(link(slug), isNull);
      }
    }
  });

  const ids = {
    'postId': 'p1',
    'roomId': 'r1',
    'showId': 's1',
    'scheduleId': 'sc1',
    'bandId': 'b1',
    'bookingId': 'bk1',
  };

  test('이동용 함수는 같은 이름의 경로 상수를 채운 값과 같다', () {
    final cases = {
      AppRoutes.recruitDetail: AppRoutes.recruitDetailOf('p1'),
      AppRoutes.chatRoom: AppRoutes.chatRoomOf('r1'),
      AppRoutes.chatMembers: AppRoutes.chatMembersOf('r1'),
      AppRoutes.show: AppRoutes.showOf('s1'),
      AppRoutes.showEdit: AppRoutes.showEditOf('s1'),
      AppRoutes.showFeedNew: AppRoutes.showFeedNewOf('s1'),
      AppRoutes.showFeedPost: AppRoutes.showFeedPostOf('s1', 'p1'),
      AppRoutes.showScheduleNew: AppRoutes.showScheduleNewOf('s1'),
      AppRoutes.showSchedule: AppRoutes.showScheduleOf('s1', 'sc1'),
      AppRoutes.showSetlist: AppRoutes.showSetlistOf('s1', 'b1'),
      AppRoutes.showBand: AppRoutes.showBandOf('s1', 'b1'),
      AppRoutes.showRoles: AppRoutes.showRolesOf('s1'),
      AppRoutes.showEntry: AppRoutes.showEntryOf('s1'),
      AppRoutes.showEntrySearch: AppRoutes.showEntrySearchOf('s1'),
      AppRoutes.ticketBooking: AppRoutes.ticketBookingOf('bk1'),
      '${AppRoutes.show}?tab=feed': AppRoutes.showOf('s1', tab: 'feed'),
      AppRoutes.band: AppRoutes.bandOf('b1'),
      AppRoutes.bandEdit: AppRoutes.bandEditOf('b1'),
      AppRoutes.bandMembers: AppRoutes.bandMembersOf('b1'),
    };

    cases.forEach((pattern, built) {
      expect(built, fill(pattern, ids), reason: pattern);
    });
  });
}
