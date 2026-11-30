# JECT-173 로컬 입장 현황 인계

기준은 published PR #31의 `8cddb056023a7d1a42b4351947d6a48389ffa09f`다.
구현 요청 범위만 수정했다. 부모가 직렬 QA를 담당하므로 이 작업에서는
FVM, 빌드, 테스트, 캡처, 커밋, PR을 실행하지 않았다. 사용자 이해·직접 확인도 미확인이다.

## 선택과 코드 사실

- `SyntheticEntryRepository.listenChanges(scope, callback)`은 같은 원장의 로컬 변경만
  동기 통지한다. 실제 admit/cancel 변경만 통지하고 조회·재입장·반복 취소는 통지하지 않는다.
  공연 데이터 변경은 `_allowed`인 현재 동일 scope 객체에만 전달한다. 회수된 범위에는
  후속 취소 통지를 보내지 않는다. 권한 전환·회수·폐기는
  이전 구독에도 알리되 이전 scope의 조회 결과는 null이다. 해제 함수는 VM 수명에 묶었다.
- 구독 등록마다 별도 토큰을 발급하므로 같은 콜백을 다시 등록해도 과거 해제가
  새 구독을 지우지 않는다. 실패한 콜백은 격리해 뒤 구독에도 권한 변경을 전달한다.
  실패 보고는 다음 microtask의 `FlutterError.reportError`로 분리한다. 보고 핸들러가
  실패해도 이미 기록한 입장 명령이 예외로 끝나지 않는다. 보고 내용은 고정 오류와
  기능 이름뿐이며 원본 예외·스택·관객 데이터는 전달하지 않는다.
  dispose는 통지와 별개로 finally에서 구독·입장 기록·티켓·신청·권한을 비운다.
- 기존 `totals(scope)`가 유일한 집계다. confirmed 티켓 단위가 분모이고 그 단위의 입장
  기록이 분자다. 금액·신청 건수·검색 결과 수·잔여 수가 아니다. 취소된 신청의 기록은
  삭제하지 않지만 기존 계산대로 분자·분모에서 제외한다.
- 기본 fixture의 분모는 **3**이다. 확인된 2매와 만료된 확인 티켓 1매를 포함한다.
  만료는 입장 가능 여부이며 입금 확인 취소가 아니다. 대기·취소·다른 공연은 제외된다.
- VM은 같은 원장의 외부 쓰기도 읽는다. 선택한 `ticketId`를 다시 검사하고 검색 행의
  다음 미사용 티켓으로 바꾸지 않는다. 외부 입장 시 선택은 duplicate, 취소 시 cancelled,
  권한 상실 시 denied가 된다. 검색어·명단·관객 상세는 권한 상실 시 폐기한다.
- 입장은 통지를 마친 뒤 같은 티켓을 다시 검사해 반환한다. 콜백에서 다른 단위가
  입장하면 최신 잔여를 반환하고, 권한/취소가 바뀌면 상세 없는 최신 거절을 반환한다.
  이번 호출이 기록한 성공도 최신 결과가 duplicate인 경우에만 admitted로 표시한다.
- `EntrySelection`은 guest 없는 대기/만료 결과에도 티켓 ID를 보관하고 명시적으로 다시
  고를 때만 새 객체가 된다. 확정 버튼은 이 선택 객체를 캡처한다. 관련 없는 변경으로
  결과 객체가 바뀌어도 현재 표시 CTA는 최신 원장을 검사해 동작한다. 과거 콜백으로는
  다른 선택이나 다시 고른 같은 티켓을 확정할 수 없다. 권한 상실 시 선택도 폐기한다.
- 자체 confirm의 동기 통지 중에는 선택 티켓의 중간 duplicate를 발행하지 않고
  최종 반환을 반영한다. 재진입 confirm도 쓰지 않는다. 외부 입장은 즉시 duplicate를
  발행하며, 자체 처리 중에도 denied/cancelled는 지연하거나 성공으로 덮지 않는다.
  통지에서 이미 취소를 반영했다면 명령 반환 시 다시 발행하지 않는다.
- `EntryStatusDisplay(totals: ...)`와 `EntryTotals.progress`가 J175 재사용 지점이다.
  J175는 같은 route scope의 상태를 전달해야 한다. 별도 원장 생성이나 카드 연결은 하지 않았다.

## 화면 계약

Layout: 기존 공연 제목 아래 인원 Text, 그 아래 진행 막대다. 새 대시보드나 버튼은 없다.
우선 정보는 입장/입금 확인 인원이며 기존 확정 버튼이 해당 흐름의 주 동작이다.
색·간격·글꼴은 `context.colors`, `AppSpacing`, `context.textStyles`를 쓴다.

| 상태 | 판단 | 표시 | 다음 행동 |
| --- | --- | --- | --- |
| 정상 초기/부분/전체 | 권한 있는 totals | 인원과 0~1 진행 막대 | 기존 티켓 조회/확정 |
| 정상 0/0 | confirmed == 0 | 0/0, 빈 막대, 확인 인원 없음 | 기존 조회 |
| 거절 | totals == null | 권한 안내, 막대 없음 | 기존 뒤로가기 |
| 외부 입장/취소 | 동일 원장 변경 통지 | 인원·검색 잔여·선택 상태 즉시 갱신 | 최신 상태의 기존 행동 |

`entry_totals` 키는 계속 **Text**에 있고 기존 인원 문구 형식을 유지한다.
`entry_progress`는 `LinearProgressIndicator`다. `entry_status_semantics`는
liveRegion의 동적 label에 인원 또는 권한 거절을 담는다. value는 별도로 두지 않고
자식 막대/Text semantics도 제외해 동일 내용을 중복 제공하지 않는다.
0/3 → 1/3 → denied의 노드 label·빈 value·자식 제외 테스트를 작성했다.
실제 VoiceOver·대비·렌더 확인은 미실행이다.

## 부모의 직렬 QA

새 회귀 사례는 저장소 14개, provider/VM 27개, widget 15개다.
저장소 테스트는 실제 통지와 계산을, provider 테스트는 외부 쓰기와 구독 수명/재진입을,
widget 테스트는 표시 연결·보관한 버튼 콜백·320/390 폭과 글자 배율 2를 검증하도록 작성했다.
기존 J171/J172 테스트를 함께 실행해야 한다. 아직 통과 결과는 없다.
리뷰 수정에서 추가한 18개는 통지 중 다른 단위 입장/권한·취소 변경의 반환,
회수된 구독의 후속 데이터 통지 차단, 대기/만료 상세의 취소 갱신, 같은 선택의
표시 중 CTA 허용과 재선택 후 과거 CTA 차단을 다룬다. 리뷰 수정 요청에 따라
이 단계에서는 git 명령과 QA를 실행하지 않았다.
2차 리뷰에서는 회귀 9개를 추가하고 기존 320/390 폭·글자 배율 2 테스트 두 개를
강화했다. count와 progress 각각의 양의 크기, viewport 및 부모 내부의 사방 경계,
두 자식의 읽기 순서를 검사한다. 레이아웃·표시 키는 변경하지 않았다.
실행은 부모의 직렬 QA에 남겼으며 새 테스트·오류 보고·화면 경계 모두 미검증이다.
마지막 수정에서는 취소/거절의 이벤트 목록을 정확히 한 건으로 검사하고,
폐기된 VM의 등록 콜백 호출 수가 admit/cancel/revoke 각각에서 증가하지 않는지
계측하도록 바꿨다. 마지막 수정도 QA·추가 리뷰 없이 반영했으며 통과를 주장하지 않는다.

`apps/mobile`에서 부모의 QA 슬롯을 확보한 뒤 순서대로 실행한다.

```sh
fvm dart format lib/features/entry test/features/entry
fvm flutter test test/features/entry test/app/entry_router_test.dart
fvm flutter analyze
fvm dart run tool/check_imports.dart
```

이후 전체 테스트는 부모의 통합 QA 범위에서 실행한다. 분석 서버는 현재 워크트리의
Flutter/Riverpod package URI를 찾지 못해 연쇄 진단을 냈다. 이 진단을 분석 통과로
취급하지 않았다. 명령 실행 환경·package 설정을 갖춘 부모 QA에서 다시 판단해야 한다.
수치 오류 시 `totals`의 티켓 단위 → scope 객체/권한 → 구독 해제 순으로 확인한다.

## 정확한 위젯 캡처 절차

기본 dev 프리뷰는 0/3이다. 0/0을 캡처하려면 **새 원장**에서
`demo-booking-pair`, `demo-booking-confirmed`만 취소하고 권한은 유지한 채
`ProviderScope`에 override한다. `EntryDemoRoot`는 자체 원장을 만들므로
이 fixture 캡처에서는 **EntryDemoView**를 직접 mount해야 한다.
제품에 fixture 토글이나 새 route는 추가하지 않았다.

아래는 부모가 필요할 때 `apps/mobile/test/entry_status_capture_test.dart`에 임시로 넣는
캡처용 코드다. 이 문서의 예제는 실행하지 않았다. 기존 테스트/생산 코드에 삽입할 필요는 없다.
한글이 Ahem 사각형이 되지 않도록 실제 앱 글꼴을 먼저 로드한다.

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

void main() {
  for (final width in [320.0, 390.0]) {
    for (final scenario in ['initial', 'partial', 'repeat', 'zero', 'denied']) {
      testWidgets('$scenario-$width', (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final fonts = FontLoader('Pretendard');
        for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
          fonts.addFont(rootBundle.load(
            'assets/fonts/pretendard/Pretendard-$weight.otf',
          ));
        }
        await fonts.load();
        final repository = SyntheticEntryRepository(
          clock: () => DateTime.utc(2026, 11, 28, 9, 30),
        );
        addTearDown(repository.dispose);
        if (scenario == 'zero') {
          repository.cancelBooking('demo-booking-pair');
          repository.cancelBooking('demo-booking-confirmed');
        }
        await tester.pumpWidget(ProviderScope(
          overrides: [entryRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const RepaintBoundary(
              key: ValueKey('capture'),
              child: EntryDemoView(),
            ),
          ),
        ));
        // mount 뒤 외부 쓰기: VM 명령/추가 탭 없이 화면이 바뀌어야 한다.
        if (scenario == 'partial' || scenario == 'repeat') {
          repository.admit(repository.scope, 'demo-unit-1');
          if (scenario == 'repeat') {
            repository.admit(repository.scope, 'demo-unit-1');
          }
        }
        if (scenario == 'denied') {
          repository.revokeOperator(repository.scope);
        }
        await tester.pumpAndSettle();
        await expectLater(
          find.byKey(const ValueKey('capture')),
          matchesGoldenFile('captures/entry-$scenario-${width.toInt()}.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
```

부모가 `fvm flutter test test/entry_status_capture_test.dart --update-goldens`를
실행하면 `apps/mobile/test/captures/`에 10장을 만든다.
initial=0/3, partial=1/3, repeat=1/3(부분 캡처와 동일), zero=0/0,
denied=권한 안내/막대 없음이 기대값이다. 캡처용 파일·PNG는 PR에 커밋하지 않고
확인 후 부모가 정리한다. 큰 글자는 MediaQuery의 `textScaler: TextScaler.linear(2)`로
별도 캡처할 수 있으며 기본 widget 테스트에도 같은 배율 사례가 있다.

실제 서버·다중 기기·카메라·QR·결제·취소 후 실제 운영 정책은 증명하지 않는다.
로컬 fixture 정책과 기존 집계를 유지했으며 J175 카드 통합은 후속 작업이다.
