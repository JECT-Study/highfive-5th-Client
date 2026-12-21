# iOS 합동 공연 정보 탭의 지도 스크롤

기준: `36762c2e` · Flutter 3.47.9 · kakao_map_sdk 1.3.1 · KakaoMapsSDK 2.12.19

## 왜 이 방법을 선택했나

같은 iPhone에서 네 조건을 4회씩 비교했다. 세로 이동 중 Flutter 프레임 시작 간격의 중앙값은 활성 카카오맵 25.001ms, 일반 Flutter 영역 8.334ms, 빈 UIView 8.333ms, **지도를 남기고 엔진만 멈춘 경우 8.334ms**였다. 이 차이는 앱의 갱신 간격이지 실제 디스플레이 FPS나 최종 코드의 성능 보장은 아니다.

그래서 정보 탭에만 렌더링 정지·재개를 적용했다. 지도를 이미지로 바꾸거나 백엔드·SDK·키·디자인을 바꾸지 않는다. 장소 확인·티켓·갤러리의 독립 지도, Android는 대상이 아니다.

## 동작과 실패 경계

1. `ConcertInfoTab._buildVenue` → `ConcertVenueMap(embedded: true)` → `_NativeMapState`에서 iOS일 때만 `VenueMapPlayback`을 만든다. `KakaoMap`과 핀을 매번 다시 만들지 않는다.
2. `VenueMapPlayback.bind`는 가장 가까운 세로 `ScrollPosition.isScrollingNotifier`에 연결한다. 드래그에서 관성으로 넘어가도 스크롤이 이어지므로 손가락을 뗀 시점이 아니라 실제 이동이 끝나야 재개한다. 한 프레임 안에 끝난 입력은 건너뛴다.
3. 지도 준비와 핀 추가가 끝나야 제어한다. 그때 이미 이동 중이면 해당 이동은 건너뛰고 다음 이동부터 적용한다. 핀 등록은 모든 지도 타일의 표시 완료를 보장하지 않는다. 실험의 950ms 준비 대기는 제품에 넣지 않았다.
4. 네이티브 요청은 직렬로 보낸다. 응답을 기다리는 동안 입력이 바뀌면 마지막 상태를 다시 확인한다. 숨은 정보 탭·덮인 경로·비활성 앱에서는 재개하지 않는다. iOS가 직접 엔진을 켠 경우 이전 요청이 뒤늦게 실패해도 이미 복귀한 지도를 오류 화면으로 바꾸지 않는다.
5. 정지 요청이 실패해도 이동 종료 시 재개한다. 진행 중인 화면에서 재개가 실패하면 기존 지도 오류·재시도 UI를 쓴다. 좌표·앱 키 교체와 재시도, 화면 제거 시 구독과 예약된 프레임 처리를 해제한다.

확인한 근거: Flutter [스크롤 상태](https://api.flutter.dev/flutter/widgets/ScrollPosition/isScrollingNotifier.html), [종료 알림](https://api.flutter.dev/flutter/widgets/ScrollEndNotification-class.html), 카카오 [iOS 엔진 수명](https://apis.map.kakao.com/ios_v2/docs/getting-started/basics/01_view/). 고정 패키지의 `KakaoMapController.swift`에서 직접 정지·재개, `KakaoMapView.swift`에서 앱 비활성·활성 시 자동 전환과 콜백을 확인했다.

## 확인 방법

- `apps/mobile`에서 `fvm flutter test test/features/performances/presentation/widgets/concert_venue_map_playback_test.dart test/features/performances/presentation/views/concert_info_scroll_test.dart`. 적용 전에는 `pause`가 없었다. 재개 도중 앱이 비활성화되거나 자동 재개가 앞서면 현재 지도까지 오류로 바뀌는 경우도 재현한 뒤 수정했다. 지도·공연·티켓 관련 테스트 113개와 포맷·분석·import·토큰 검사를 통과했다.
- `fvm flutter test --no-pub` 전체 4,001개 통과. 소스가 일치하는 영문 경로 사본에서 `fvm flutter build ios --profile --flavor dev --no-pub --no-codesign -t lib/main.dart` 성공. 서명·설치·배포하지 않았다.
- 직접 확인은 **실험 앱이 아니라 이 변경이 포함된 일반 개발 앱**에서 한다. 첫 진입 직후와 지도가 보인 뒤 각각 지도 위부터 빠르게 밀고, 손을 떼어 관성으로 이동시킨다. 반대로 다시 밀거나 탭을 전환하고, 다른 화면·홈으로 갔다 돌아온다. 빈 타일이나 핀 깜빡임 없이 같은 장소가 남고 이동 후 지도 입력이 복원되는지 본다.
- 멈춰 있으면 현재 탭·경로·앱 활성 여부 → 지도·핀 준비 → 스크롤 종료 → 네이티브 재개 신호와 재시도 순으로 확인한다. 문제가 반복되면 정보 탭의 재생 제어 연결만 제외해 기존 상시 활성 동작으로 되돌릴 수 있다.
- 위젯 테스트는 실제 SDK 채널을 모의한다. 사람의 터치·실제 지도 표시, 최종 빌드 성능과 운영 녹화 환경은 별도 검증 대상이다. 구현 승인과 사용자 직접 확인, 배포 승인은 별개다.
