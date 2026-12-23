# 합동공연 생성

`POST /api/v1/concerts`

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`). 2026-12-01 Swagger의 공연 생성·내 밴드 목록과 Notion의 합동공연 생성(JECT-217)을 확인했다. 둘이 다르면 Swagger를 따른다.
- BE 명세를 앱에서 쓰는 부분만 옮겼다. 명세가 바뀌면 이 파일과 `features/performances/data/dto/concert_create_dto.dart`를 같이 고친다.
- 일반 dev·prod 앱은 로그인한 사용자의 대표 밴드를 조회한 뒤 생성 API를 호출한다. 테스트에서는 개발 서버에 데이터를 남기지 않고 HTTP 응답을 재현한다.
- 요청한 밴드(`bandId`)가 주최 팀(라인업 1번)이 되고, 만든 사람(그 밴드의 대표자)이 초기 주최 대표자가 된다.

## 진입·임시 데이터의 경계

- 홈과 내 공연은 `context.push<int>(AppRoutes.showNew)`로 진입한다. 주최 밴드가 지정되지 않았으면 내 대표 밴드를 조회한다. 대표 밴드가 하나면 바로 생성 폼을 열고, 둘 이상이면 선택 시트를 연다. 대표 밴드가 없으면 안내를 표시한다.
- `GET /api/v1/users/me/bands`가 반환한 `data.bands`에서 `role == LEADER`인 밴드만 선택할 수 있다. 선택에 쓰는 값은 `bandId`와 `name`이다. 방 코드와 응답 본문은 로그에 남기지 않는다.
- 폼에서 저장하면 현재 계정의 목록으로 대표 자격을 다시 확인하고 공연을 생성한다. 서버가 반환한 양수 ID의 상세 화면으로 이동한다. 대표 여부의 최종 판단은 서버가 한다.
- 개발 빌드에서 `--dart-define=MOCK_CONCERT=true`를 지정하면 샘플 밴드와 메모리 저장소를 쓴다. 임시 공연은 음수 ID를 반환하며 생성 폼을 닫는다.

## 요청

| 필드 | 타입 | 필수 | 서버 검증 | 앱에서 |
| --- | --- | --- | --- | --- |
| bandId | Long | O | | 현재 세션의 대표 밴드 목록에서 고른 ID |
| title | String | O | 공백 불가, 최대 30자 | 앞뒤 공백을 빼고 보낸다 |
| genres | String[] | O | 1개 이상, `ROCK`·`INDIE`·`METAL`·`PUNK`·`POP`·`JAZZ`·`ETC` | 직접입력을 고르면 `ETC`를 포함한다 |
| genreCustomName | String | `ETC` 선택 시 | 한글·영문·숫자, 최대 10자. `ETC` 미선택 시 null | 앞뒤 공백을 뺀 뒤 1~10자인지 확인해 보낸다 |
| recruitTeamCount | Integer | O | 1 이상 | 주최 팀 제외, 1부터 |
| performDate | LocalDate | - | 오늘보다 이전이면 거절, null = 미정 | 생성 시안에서 필수 정보라 꼭 고르게 한다 |
| startTime · endTime | LocalTime | - | 함께 보내거나 함께 null | 공연 정보 수정과 같은 입력칸에서 고른다. 처음에는 "아직 미정이에요"이고, 체크를 풀면 시작과 종료를 모두 골라야 한다. `HH:mm:ss`로 보내고 미정이면 두 필드를 생략한다 |
| place · address | String | - | 100자 · 200자 | 위치 확인에서 확정한 장소명과 주소. 상세 주소가 있으면 기본 주소 뒤에 공백 한 칸을 두고 붙인다. 미정이면 두 필드를 생략한다 |
| region | String | - | 시·도 코드 (예: `SEOUL`) | 카카오 주소의 시·도를 서버 지역 목록과 대조해 찾은 코드만 보낸다 |
| latitude · longitude | Number | - | 위도 −90~90, 경도 −180~180 | 장소를 확정하고 두 좌표가 유효할 때만 함께 보낸다 |
| rentalFee | Integer | - | 0 이상, null = 미정 | "아직 미정이에요"면 null |
| posterImageUrl | String | - | 업로드한 포스터의 HTTP(S) `fileUrl`, 최대 500자 | 포스터를 고르면 업로드에 성공한 주소를 보내고, 고르지 않으면 생략한다 |

```json
{
  "bandId": 1,
  "title": "겨울 합동공연",
  "genres": ["ROCK", "ETC"],
  "genreCustomName": "슈게이즈",
  "recruitTeamCount": 3,
  "performDate": "2026-12-20",
  "startTime": "18:00:00",
  "endTime": "21:00:00",
  "place": "예시 공연장",
  "address": "서울 마포구 예시로 10",
  "region": "SEOUL",
  "latitude": 37.5484,
  "longitude": 126.9201,
  "rentalFee": null
}
```

## 입력 순서

공연 정보 수정과 같다: 포스터 → 제목 → 장르 → 날짜 → 시간 → 장소 → 대관비 → 모집 팀 수. 시간·장소·대관비·팀 수 입력칸은 두 화면이 `presentation/widgets/concert_form_fields.dart`를 함께 쓴다. 한쪽만 고치지 않는다.

## 포스터 업로드

앨범에서 사진을 고르면 폼에 미리보기가 표시된다. 저장할 때 `POST /api/v1/uploads/presigned-url`에 `purpose: CONCERT_POSTER`, 사진의 `contentType`, 바이트 단위 `fileSize`를 보낸다. 사진은 0바이트를 초과하고 10MB 이하여야 한다.

저장소의 `uploadUrl`로 사진을 PUT할 때는 인증 헤더를 생략하고, 발급 때 사용한 MIME과 바이트 수를 그대로 보낸다. 업로드에 성공해야 공연 생성 요청에 `fileUrl`을 넣는다. 업로드가 실패하면 공연 생성 요청을 보내지 않고, 다시 저장할 때 업로드 주소를 새로 받는다. 사진 업로드를 마치고 공연 저장만 실패했다면 같은 폼에서 같은 사진의 완료 주소를 재사용한다. 개발용 샘플 밴드에서는 사진을 로컬로 미리 본다.

## 공연장 지도와 좌표

홈이나 내 공연에서 **합동 공연 만들기 → 공연 장소**를 열어 이름을 입력한다. 검색 결과를 누르면 위치 확인 화면에 해당 장소의 지도 핀, 이름, 주소가 표시된다. 도로명 주소가 비어 있으면 지번 주소를 사용한다. 층·호수 등 상세 주소는 선택 입력이다. **이 장소로 선택**을 누르면 생성 폼에 반영되고, **다시 검색** 또는 뒤로 가기를 누르면 이전 검색 결과로 돌아간다. 공연을 만들 때 확정한 장소명·주소와 사용 가능한 좌표·지역 코드를 전송한다. [피그마 위치 확인](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2217-123503)

검색 결과에 위도나 경도가 없거나 허용 범위를 벗어나면 장소를 확정할 수 없다. **다시 검색**을 누르면 기존 검색 결과로 돌아간다. 공연을 생성하거나 수정할 때 장소를 미정으로 두는 것은 가능하다.

검색은 등록된 `http://localhost` 출처에서 카카오맵 JavaScript SDK의 `Places.keywordSearch`를 호출한다. 앱 설정에는 JavaScript 앱 키를 사용한다. 검색 오류가 계속되면 네트워크, 카카오맵 사용 설정, JavaScript 키의 등록 도메인을 확인한다. [카카오 장소 키워드 검색](https://apis.map.kakao.com/web/documentation/#services_Places_keywordSearch)

공연 생성·수정에서 장소를 검색하면 첫 페이지에 한해 입력어와 ‘입력어 공연장’을 동시에 검색한다. 이미 ‘공연장’이 들어 있으면 한 번만 호출한다. 카카오 분류에 ‘공연장’이 있는 장소를 먼저 보여 주고 일반 검색의 나머지 장소도 유지한다. 추가 검색이 실패하거나 일반 응답 후 1초를 넘기면 일반 결과만 사용한다.

더보기는 원래 검색의 다음 페이지를 사용한다. 카카오 장소 ID로 중복을 제거하며 ID가 없으면 이름·주소·좌표를 함께 비교한다. 두 검색을 합쳤을 때 검색 결과 수는 지금까지 불러온 고유 장소 수다.

Android와 iOS의 dev 빌드에서 왼쪽 위 **DEV 띠를 길게 누른 뒤 → DEV · 공연장 지도**를 열면 홍대 일대의 카카오 지도를 확인할 수 있다. 지도 화면을 열 때 해당 flavor의 기존 카카오 네이티브 앱 키로 초기화한다. 기기 위치 권한은 필요하지 않다. [카카오맵 설정](https://developers.kakao.com/docs/latest/ko/kakaomap/common)

Android는 ARM 기기나 ARM64 에뮬레이터에서 확인한다. 인증 오류가 나면 사용한 flavor의 네이티브 앱 키에 Android 패키지명과 **설치된 APK의 서명 키 해시**가 함께 등록되어 있는지 확인한다. 로컬 디버그와 Play 배포 앱은 서명이 다를 수 있다. [Android 키 해시](https://developers.kakao.com/docs/latest/ko/android/getting-started#before-you-begin-add-key-hash)

[카카오 검색 응답](https://developers.kakao.com/docs/latest/ko/local/dev-guide#search-by-keyword)의 `place_name`은 장소명, `y`는 위도, `x`는 경도다. 서버는 좌표를 소수점 아래 7자리로 반올림해 저장하고 공연 상세에 반환한다. 장소명이 없으면 좌표도 없어야 한다. [서버 PR #109](https://github.com/JECT-Study/highfive-5th-Server/pull/109) · [개발 서버 명세](https://dev-api.highfive-app.link/v3/api-docs)

위치 확인 화면을 열 때 기존 `GET /api/v1/codes?types=REGION` 목록을 재사용한다. 주소 첫 단어와 서버 지역 이름을 같은 약칭으로 맞춰 비교한다. 지역 목록을 읽지 못하거나 일치하는 지역이 없어도 장소와 좌표는 저장할 수 있다.

## 응답 (201)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| concertId | Long | X | 만든 공연 ID |

```json
{ "status": 201, "code": "COMMON_000", "message": "요청이 성공했습니다.", "data": { "concertId": 12 } }
```

## 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 400 | COMMON_004 · COMMON_001 · CONCERT_010 | 필수값·길이·형식·코드 오류 | "입력한 내용을 확인해 주세요" (앱 검증이 먼저 막는다) |
| 400 | CONCERT_002 | 공연 날짜가 오늘 이전 | 날짜 칸에 오류 표시 + 안내 |
| 403 | AUTH_005 | 밴드 대표자가 아님 | 안내 후 이전 화면 |

결과 조회·멱등성 키 계약이 없다. 그래서 앱은 실패를 두 가지로 나눈다.

- 다시 보내도 되는 실패: 본문을 보내기 전 연결 실패(`NetworkException`), 입력 오류, 그 밖의 4xx. 고치거나 다시 누른다.
- 만들어졌는지 모르는 실패: 본문 전송 후 연결 끊김·응답 시간 초과, 3xx·5xx, 성공 응답을 해석하지 못함. 생성 저장소가 현재 세션에서 밴드별로 기억해 화면 재진입 후에도 같은 밴드의 POST를 막는다. 앱 재시작까지 보장하는 영속 잠금은 아니므로 최종 중복 방지는 서버의 조회·멱등성 계약이 필요하다. 생성 POST는 자동 리다이렉트를 하지 않는다.
- 화면이 폐기되면 요청을 취소한다. 이미 서버가 받은 요청을 되돌리는 것은 아니다. 본문 전송 전 취소는 결과 불명 잠금을 남기지 않는다.

## 아직 없는 것

- 현재 공연 생성은 홈과 마이페이지의 내 공연에서 `/shows/new`로 진입한다. 밴드 프로필에는 공연 생성 버튼이 없다.
- 선택할 수 있는 장르의 최대 개수는 합의가 필요하다.
