import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../features/performances/models/concert_venue.dart';
import '../features/performances/presentation/views/concert_venue_confirmation_view.dart';
import '../features/performances/presentation/views/concert_venue_search_view.dart';
import '../features/schedules/models/schedule_place.dart';
import '../shared/theme/app_colors.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/widgets/app_icon.dart';
import 'providers.dart';

/// 일정 폼을 그대로 둔 채 검색 → 위치 확인만 쌓고 선택 결과를 돌려준다.
Future<SchedulePlace?> pickSchedulePlace(BuildContext context) async {
  final env = ProviderScope.containerOf(context).read(appEnvProvider);
  final navigator = Navigator.of(context);
  final selected = await navigator.push<ConcertVenue>(
    MaterialPageRoute(
      builder: (context) => ConcertVenueSearchView(
        javascriptAppKey: env.kakaoMapJavascriptKey,
        onConfirmVenue: (venue) => Navigator.of(context).push<ConcertVenue>(
          MaterialPageRoute(
            builder: (_) => ConcertVenueConfirmationView(
              venue: venue,
              nativeAppKey: env.kakaoNativeAppKey,
            ),
          ),
        ),
      ),
    ),
  );
  if (selected == null || selected.coordinates == null) return null;
  return SchedulePlace(
    name: selected.name,
    address: selected.address,
    latitude: selected.coordinates!.latitude,
    longitude: selected.coordinates!.longitude,
  );
}

/// Figma 상세의 로컬 위치 표시. 조회만으로 좌표를 SDK나 외부로 전달하지 않는다.
Widget schedulePlaceMap(BuildContext context, SchedulePlace _) => ColoredBox(
  color: context.colors.fillNormal,
  child: Center(
    child: AppIcon(
      AppIcons.location,
      size: AppSpacing.x8,
      color: context.colors.labelNormal,
    ),
  ),
);

/// 외부 입력 문자열을 URL로 쓰지 않고 검증한 좌표만 카카오 공식 URL에 넣는다.
Future<bool> openSchedulePlace(SchedulePlace place) async {
  final coordinates = place.coordinates;
  if (coordinates == null) return false;
  final point = '${coordinates.latitude},${coordinates.longitude}';
  for (final uri in [
    Uri(scheme: 'kakaomap', host: 'look', queryParameters: {'p': point}),
    Uri.https('map.kakao.com', '/link/map/$point'),
  ]) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } on PlatformException {
      // 앱 미설치·OS 거절이면 다음 공식 링크를 시도한다.
    } on MissingPluginException {
      // 실행 채널이 없는 환경도 화면에서 같은 실패 안내를 받는다.
    }
  }
  return false;
}
