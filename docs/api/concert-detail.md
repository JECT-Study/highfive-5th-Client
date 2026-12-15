# JECT-148 공연 상세 계약

출처: 2026-11-29 Swagger의 `GET /api/v1/concerts/{concertId}`.
2026-11-28 Notion 초안(JECT-227)은 이력으로만 참고한다.
인증된 dev 서버에서의 실제 응답은 아직 확인하지 않았다.
POST·PUT DTO, 티켓 계약, 라인업·피드·일정, 화면·경로는 이번 범위 밖이다.

## 읽는 순서

`app/di.dart`의 `setupDi` → `ConcertRepository.fetchDetail(int concertId)` → `ConcertDetail`.
`FakeConcertRepository`는 과거 테스트와 오류 재현용으로 남아 있다.
화면의 공용 조회는
`features/performances/presentation/providers/concert_detail_providers.dart`의
`concertRepositoryProvider`, `concertDetailProvider(int concertId)`를 사용한다.
후자는 `FutureProvider.autoDispose.family`이며 쓰기 담당자가 성공 후 해당 ID를 invalidate한다.
403·404는 자동 재시도하지 않고 즉시 오류로 전달한다.
실서버 경로는 Service가 응답 `data`를 `ConcertDetailDto.fromJson`으로 읽고
Repository가 `toModel()`로 변환한다.
마이페이지의 내 공연과 공연 이력은 목록 API가 돌려준 `concertId`로 이 상세를 연다. 두 밴드가 같은 공연에 참여해도 목록 행과 상세 진입점은 하나다. [내 공연 목록 계약](./my-concerts.md)

## 응답

[예시 JSON](examples/concert-detail.json)은 Swagger 형태를 따른 현실적인 응답이다.
두 권한은 false, `newInquiryCount`는 0이며 개인정보는 넣지 않았다.
DTO는 envelope가 아닌 `data`를 받는다.

| 필드 | Dart DTO / 모델 | null |
| --- | --- | --- |
| concertId, hostBandId, version | int | 불가 |
| title, updatedAt | String | 불가 |
| genres / myBandIds | List\<String\> / List\<int\> | 불가 |
| genreCustomName | String? | 누락·null 허용 |
| recruitTeamCount | int | 불가 |
| performDate, startTime, endTime | String? | 미정이면 null |
| place, address, region, posterImageUrl | String? | 가능 |
| latitude, longitude | DTO의 double? 두 값, 모델의 `VenueCoordinates?` | 누락·null 허용 |
| rentalFee | int? | 가능 (0원과 다름) |
| status | ConcertStatus | 불가 |
| myPermissions | ConcertPermissions | 불가 |
| recruitment | ConcertRecruitment? | 공고 없으면 null |

[공연 정보 탭](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2217-123254)은 장소명과 유효한 좌표 쌍이 있으면 주소 아래에 높이 120의 카카오 지도와 핀을 표시한다. 주소로 위치를 재검색하지 않는다. 좌표가 없거나 일부만 있거나 범위 밖이면 지도 공간 없이 텍스트를 유지한다. [생성·수정 시 좌표 규칙](./concert-create.md#공연장-지도와-좌표)

공연 상세 헤더는 `data.genres`의 `ETC` 자리에 `data.genreCustomName`의 앞뒤 공백을 뺀 이름을 표시한다. 이름이 누락되거나 null·공백이면 `기타`로 표시한다.

배포된 공연 상태는 PREPARING / SELLING / ENDED이며 모두 지원한다.
BEFORE_RECRUIT / RECRUITING / SALE_PAUSED / SALE_CLOSED는 이전 초안 응답과의
호환을 위해 도메인에 남겨 두었다. 그 밖의 값은 클라이언트 sentinel `unknown`이다. 모집 상태는 RECRUITING / CLOSED /
`unknown`이다. 새 코드의 의미와 상태 전이를 추측하지 않는다.

`myPermissions`는 `isHostLeader`, `isTeamLeader` 두 필수 bool뿐이다.
누락·null·다른 타입이면 파싱 실패한다. ID 비교나 상태로 권한을 만들어내지 않는다.
실제 쓰기 권한은 서버가 최종 판단한다.

`recruitment`의 필수 필드는 recruitPostId(int), status(RecruitmentStatus),
deadline(String), joinedTeamCount(int), recruitTeamCount(int), newInquiryCount(int).
최상위와 모집 객체의 recruitTeamCount는 각 원문 값을 보존한다.

## 미확정 항목과 선택 이유

- LocalDate·LocalTime·LocalDateTime은 시간대 없는 문자열로 보존한다.
  UTC 변환이나 임의 날짜 결합 없이 수정 요청에 version과 원래 값을 전달할 수 있다.
- 장르·지역은 서버의 문자열을 보존한다. 장소를 새로 고를 때만 지역 목록과 대조한다.
- 레거시 상태 값은 새 응답에서 나오지 않는다고 가정하지 않고 계속 파싱한다.
- nullable 필드는 누락도 null로 읽는다. 필수 비nullable 필드는 누락을 기본값으로 숨기지 않는다.
- 정수 converter는 JSON 정수만 받는다. 기본 생성기의 `num.toInt()`로 소수 ID·버전·금액·개수를
  절삭하지 않는다. 잘못된 응답은 파싱 실패다.
- 과거 fake는 공연 12 하나와 false 권한을 기본으로 가진다. 생성자로 공연 목록과
  접근 금지 ID를 주입해 테스트에서 성공·없음·권한 거부를 재현한다. 앱 기본 등록이 아니다.

## 작업·학습 기록

구현·커밋·푸시·PR은 이번 요청에서 승인받았다. 설명 제공과 자동 QA는 사용자 이해 완료나
직접 확인을 뜻하지 않는다. 핵심 선택은 서버의 version·null·권한을 바꾸지 않는 것이다.
누락 권한을 true로 채우면 관리 버튼이 잘못 열리고 version을 새로 만들면 수정 충돌을
놓치므로, 필수값 파싱 실패와 명세 예시 변환을 각각 테스트한다.

## 검증과 장애 확인

`apps/mobile`에서 다음 명령으로 CLI 계약을 직접 확인한다.

```sh
fvm dart run tool/prove_concert_contract.dart ../../docs/api/examples/concert-detail.json
fvm flutter test test/features/performances test/app/concert_di_test.dart
```

CLI는 예시 JSON의 DTO 변환과 과거 fake의 not-found·forbidden 오류를 실행한다.
실제 DI 테스트는 공식 `InMemorySharedPreferencesAsync`를 사용한다.
이를 위한 dev dependency만 명시했으며 런타임 의존성 버전은 바꾸지 않았다.
실패하면 JSON의 `data`/필수 권한/version → DTO 변환 → DI 등록 순서로 확인한다.
인증된 실서버 GET 호환성과 사용자 직접 확인은 미확인이다.
