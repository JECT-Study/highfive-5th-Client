# JECT-153 공연 정보 수정 미리보기

계약 기준은 개발 서버 Swagger의 `PUT /api/v1/concerts/{concertId}`다.
**인증된 실서버에서의 PUT 성공은 아직 확인하지 않았다.** 실행 검증은 루프백 테스트에서만 했다.

## 앱 흐름

`/shows/:showId/edit` → `ConcertEditView` → 공용 `concertDetailProvider(id)`(JECT-148)
→ `ConcertEditForm` → 확인 팝업 → `ConcertEditViewModel.save`
→ `ConcertEditRepository.update` → `RemoteConcertEditRepository`.
`FakeConcertEditRepository`는 과거 테스트용으로 남아 있다.

- 공연 페이지가 읽은 상세·version을 그대로 재사용하며 직접 진입하면 ID로 상세를 읽는다.
- 폼은 `(concertId, version)`으로 구분한다.
- 저장이 끝나면 **수정 기능의 ViewModel**이 공용 상세를 invalidate한다. 전역 갱신 구독은 추가하지 않는다.
- 라우터는 이전 화면에 `true`를 돌려주고, 이전 화면이 없으면 홈으로 간다.

## 입력 규칙

| 항목 | 처리 |
| --- | --- |
| 제목 | 공백 정리, 1~30자 |
| 장르 | 1개 이상, 기존에 있던 알 수 없는 코드는 보존 |
| 직접 입력 장르명 | `ETC` 선택 시 상세의 이름을 입력란에 채운다. 저장하려면 앞뒤 공백을 뺀 한글·영문·숫자 1~10자가 필요하다. 이름만 바꿔도 장르 변경으로 처리한다 |
| 날짜 | 바꿀 때 오늘(서울 기준) 이전·진행 중 모집 마감일 이전은 제한 |
| 시간 | 시작·종료를 함께 입력하거나 함께 미정, `HH:mm` 입력 |
| 장소명·주소 | 각각 100자·200자. 지도에서 장소를 확정하면 장소명과 상세 주소까지 함께 채운다. 검색을 취소하면 기존 값을 유지하며 직접 수정할 수도 있다. |
| 대관비 | 0~2,147,483,647 정수 또는 미정. 입력 중 숫자 원문, 입력 종료 후 쉼표 표시 |
| 모집 팀 수 | 합류 팀 수보다 적게 줄이지 못함. 주최 대표자에게만 조절 버튼 활성화 |
| 좌표 | 장소를 바꾸지 않으면 유지한다. 검색으로 확정하면 새 좌표를 쓴다. 장소명·주소를 직접 바꾸거나 미정으로 바꾸면 이전 핀을 지운다 |
| 지역 | 검색한 주소의 시·도에 해당하는 서버 코드를 사용한다. 주소가 그대로면 기존 코드를 보존하고, 미정으로 바꾸거나 새 주소의 지역을 모르면 null로 보낸다 |
| 포스터 | 새 사진을 고르면 포스터만 바꿔도 저장할 수 있다. 선택하지 않으면 상세에서 받은 URL 또는 null을 유지한다 |
| version | 상세에서 읽은 값을 보내고 서버가 충돌을 판단 |

서버 상세의 `status: ENDED`인 공연은 정보 탭에서 기록으로 볼 수 있다. 참여 팀 수는 실제 명단에서 가져오고, 수정 버튼과 모집·편집 동작은 숨긴다. 수정 주소로 직접 들어가도 폼 대신 종료 안내를 표시한다.

사용자가 수정을 확인한 직후 상세를 한 번 더 조회한다. 그사이 공연이 종료됐거나 조회에 실패하면 PUT을 보내지 않는다. 조회와 PUT 사이의 상태 전환은 서버의 쓰기 시점 검사가 필요하다.

같은 version의 동시 저장은 한 번만 성공하며 먼저 저장한 값을 덮어쓰지 않는다.
값이 바뀌지 않았으면 저장하지 않는다. 충돌 재조회 중에는 이전 폼을 숨긴다.
로딩·없음·볼 수 없음·재시도 상태, 입력 오류, 저장 중 잠금, 수정 확인·나가기 팝업을 처리한다.

## PUT 구현과 루프백 계약 검증

`RemoteConcertEditRepository` → `ConcertEditService` → `ConcertUpdateRequestDto.toJson()`을 보존한다.
실패는 `ConcertUpdateErrorDto`에서 HTTP 상태·코드·필드 오류를 받고 `ConcertEditFailure`로 변환한다.
`test/features/performances/data/repositories/concert_edit_repository_test.dart`가 이 실제 구현을
이 기기 안의 HTTP 서버로만 호출한다.

2026-12-07 개발 서버 Swagger에서 `genreCustomName`의 조건을 확인했다. `ETC`가 있으면 한글·영문·숫자로 된 최대 10자의 이름을 보내고, 없으면 null을 보낸다.

| 키 | 예시에서 보내는 값 |
| --- | --- |
| title | 제목 |
| genres | 장르 코드 목록 |
| genreCustomName | `ETC`를 고르면 앞뒤 공백을 뺀 이름, 해제하면 null |
| recruitTeamCount | 모집 팀 수 |
| performDate | `yyyy-MM-dd` 또는 null |
| startTime / endTime | `HH:mm:ss` 또는 null |
| place / address | 장소명·주소 또는 null |
| region | 시·도 코드 또는 null |
| latitude / longitude | 위도·경도 숫자 쌍 또는 둘 다 null |
| rentalFee | 정수 또는 null |
| posterImageUrl | 포스터 교체 시 `CONCERT_POSTER`로 올린 사진의 `fileUrl`. 그 외에는 상세의 URL 또는 null |
| version | 상세에서 읽은 version |

선택 항목도 키를 빼지 않고 null까지 포함한다. 테스트는 실제 서비스·직렬화를 루프백 서버로 호출해 메서드·경로·본문 15개 키,
응답 예시의 입력 오류·충돌·실패 분류와 연결 끊김을 확인한다.
**이 예시 통과는 실제 서버 호환성·실제 PUT 성공을 증명하지 않는다.**

포스터를 교체하면 저장을 확인한 뒤 업로드 주소를 발급받고 저장소에 사진을 PUT한다. 업로드가 실패하면 사진을 유지해 다시 시도할 수 있다. 공연 정보는 저장소 PUT 성공 후에 수정한다. 개발용 예시 공연의 포스터는 화면에서만 미리 본다. [포스터 업로드 요청과 헤더](./concert-create.md#포스터-업로드)

ViewModel은 테스트 대역으로 결과 미확인 상태도 검증한다. 이때는 최초 제출값을 보관하고
기존 버튼으로 조회만 재확인한다. 폼이 새 상세로 채워져도 확인 기준을 바꾸지 않고 종료 확인을 거친다.
화면이 닫히거나 provider가 재생성된 뒤의 응답은 반영하지 않는다.

## 화면과 공통 위젯

Figma 공연정보수정·수정 확인·나가기 팝업 구조를 공통 토큰과 위젯으로 구현했다.
긴 변경값은 줄바꿈하고 팝업 내용만 스크롤한다. 장소명·주소는 별도 줄로 표시한다.
연도가 다른 날짜 변경은 연도도 보여준다.

- `CalendarWeekRow.padding`은 생성 화면의 호출과 호환된다. 생략 시 44px 날짜 칸을 우선 확보한다.
- `AppBottomSheet.horizontalPadding` 기본값은 기존 토큰이고 좁은 달력에서만 줄인다.
- `AppTextField.focusNode`로 대관비의 포커스별 표시 형식을 처리한다.

## 제한과 후속 작업

- 인증된 dev 서버에서의 GET·PUT 통합 검증은 남아 있다.
- 장르 선택값은 `concert_edit_genres.dart`에 둔다. 백엔드 enum은 유지하고 코드 API 사용이 정해지면 공용 테이블로 합친다.
- 이전 공연에 지도를 추가할 때는 이름·주소가 그대로여도 검색 결과를 다시 확정할 수 있다. 저장 결과 재조회는 서버의 좌표 반올림 오차를 허용한다. [좌표와 지역 규칙](./concert-create.md#공연장-지도와-좌표)
- 공연 삭제·참여 팀 관리는 별도 기능이다. 푸시 발송을 약속하는 문구는 표시하지 않는다.
- 실기기·시뮬레이터와 사용자 직접 확인은 별도다.

## 문제가 생기면

경로 ID → 상세 provider 상태 → 폼 검증 → ViewModel 상태 → 조회·수정 DI 등록 순서로 확인한다.
상세 반영은 수정 기능의 invalidate와 서버가 돌려준 새 version을 확인한다.
