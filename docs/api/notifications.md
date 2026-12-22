# 알림·푸시 (JECT-205)

2026-12-09 dev Swagger(`https://dev-api.highfive-app.link/swagger-ui/index.html`)의 알림 API 8개를 연결하고, BE 알림 연동 가이드(김두현)의 푸시 형식·앱 상태별 처리를 따랐다. 2026-12-03 첫 PR(#65)은 API 없이 메모리 목록·기기 저장으로 만들었고, 이번에 서버로 바꿨다.

## 연결한 API

| API | 앱이 부르는 때 | 오류 처리 |
| --- | --- | --- |
| `GET /api/v1/notifications?page&size` | 알림 화면을 열 때(1페이지), 목록 끝이 보일 때(다음 페이지), 당겨서 새로고침, 앱을 켜 둔 동안 푸시를 받았을 때, 앱으로 돌아왔을 때 | 첫 페이지 실패: "다시 시도" 화면. 다음 페이지 실패: 목록 끝 `더 불러오기`. 다시 읽기 실패: 보던 목록 유지. `COMMON_004`(10000 넘는 page)는 앱이 보내지 않는다 |
| `GET /api/v1/notifications/unread-count` | 홈 종 점. 홈을 열 때, 읽음·모두 읽음·새로고침 뒤, 푸시를 받았을 때, 앱으로 돌아왔을 때 | 실패하면 점을 숨긴다 |
| `PATCH /api/v1/notifications/{id}/read` | 알림 한 줄을 누를 때. 먼저 읽음으로 보이고 보낸다 | `NOTIFICATION_001`(없는 알림·다른 회원 알림): 목록에서 뺀다. 그 밖의 실패: 안 읽음으로 되돌린다 |
| `PATCH /api/v1/notifications/read-all` | 상단 "모두 읽음" (겹쳐 눌러도 한 번) | 실패: 목록은 그대로 두고 "모두 읽음으로 바꾸지 못했어요" 토스트 |
| `PUT /api/v1/device-tokens` `{token, platform}` | 로그인 뒤, 허용 팝업에서 허용한 뒤, 설정에서 푸시를 켜 OS 권한을 얻은 뒤, 앱으로 돌아왔는데 OS 권한이 켜졌을 때, FCM 토큰이 바뀔 때. OS 알림 권한이 있을 때만 | 실패해도 화면을 막지 않는다. 다음에 앱을 열거나 토큰이 바뀌면 다시 보낸다. `COMMON_004`는 앱이 보내지 않는 값(빈 토큰·512자 초과·IOS/ANDROID 밖)이다 |
| `DELETE /api/v1/device-tokens` | 로그인 중 OS 알림 권한이 없을 때 (로그인 뒤, 허용 팝업에서 나중에·거부, 앱으로 돌아왔는데 OS 설정에서 꺼져 있을 때) | 실패해도 화면을 막지 않는다 |
| `GET /api/v1/users/me/notification-settings` | 설정 화면을 열 때 | 실패: 알림 묶음에 "알림 설정을 불러오지 못했어요 · 다시 시도" 줄 |
| `PUT /api/v1/users/me/notification-settings` | 설정 토글을 바꿀 때마다 4개를 모두 보낸다 (차례로 보내 마지막 값이 남는다) | 실패: 서버가 마지막으로 확인한 값으로 되돌리고 "알림 설정을 저장하지 못했어요" 토스트 |

- 모든 알림 API의 `AUTH_004`(탈퇴했거나 없는 회원)는 세션 만료로 알려 로그아웃한다. 요청 중 계정이 바뀌었으면 새 세션은 끝내지 않는다 (`callNotificationApi`, `data/repositories/notification_repository.dart`).
- 로그아웃·탈퇴하면 서버가 기기 토큰을 지우므로 `DELETE /device-tokens`를 부르지 않는다. 앱은 진행 중인 등록 결과를 버리고 FCM 기기 토큰도 버린다 (늦게 도착한 등록이 있어도 이전 계정의 푸시가 오지 않게).
- 토큰 값은 로그·prefs에 남기지 않는다.

## 화면

| 화면 | 동작 |
| --- | --- |
| 알림 화면 `/notifications` | 서버 목록을 20개씩 읽는다. 칩(전체·문의·공연 소식·티켓)은 서버 `category`로 앱에서 거른다 (서버에 분류 필터가 없다). 칩으로 거른 목록이 짧아도 끝이 보이면 다음 페이지를 읽는다. 제목·본문은 서버 `title`·`body` |
| 알림 한 줄 누르기 | 읽음으로 바꾸고 `targetType`으로 연다: `BAND` → `/bands/:id`, `CHAT_ROOM` → `/chat/:id`, `CONCERT` → `/shows/:id`의 알림 종류에 맞는 탭, `TICKET_APPLICATION` → 그 신청이 있는 공연의 티켓 관리 탭. 대상이 없으면 읽음만. 종류별 이동은 [아래 표](#알림-종류별-이동) |
| 홈 종 | 안 읽은 알림이 있으면 오른쪽 위에 점 (알림 목록의 안 읽음 점과 같은 지름 7·`accentStrong`). Figma 홈에 점이 없어 정한 모양이다 |
| 설정 > 알림 | "푸시 알림 받기"는 서버에 따로 없다. OS 권한이 있고 4개 중 하나라도 켜져 있으면 켜진 것으로 보인다. 끄면 4개를 모두 끈다. 켜면 OS 권한을 묻고, 4개가 모두 꺼져 있었으면 모두 켠다 |
| 알림 허용 팝업 | 로그인 성공 뒤 로그인 화면에 머문 채 한 번 묻는다. 물었는지는 기기에 남긴다. 허용이면 OS 권한 창, 나중에·거부면 OS 권한이 없어 푸시가 오지 않는다(알림 화면에는 쌓인다). 서버 설정은 바꾸지 않는다 |
| 앱을 켜 둔 동안 푸시를 받으면 | 화면 위 배너에 `notification.title`과 `body`를 4초 동안 보인다(하나만 있으면 한 줄). 누르면 아래 '푸시를 누르면'과 같고 위로 밀면 닫힌다. 새 푸시가 오면 앞의 배너를 바꾼다. 보고 있는 채팅방의 새 메시지는 생략한다. 열린 알림 화면(고른 칩 유지)과 홈 종 점은 계속 갱신한다. 앱 안에서 알림을 만들지 않는다 |
| 푸시를 누르면 | `data.notificationId`를 읽음으로 바꾸고(`PATCH .../read`, 실패해도 이동) `targetType`·`targetId`로 대상 화면을 연다. 대상 키가 없으면 알림 화면. 로그인 전이면 로그인 뒤 연다 |
| dev 예시 | `--flavor dev --dart-define=MOCK_NOTIFICATIONS=true`면 서버 대신 합성 알림 9개(메모리, 세션마다 새로)와 기기 저장 설정을 쓰고 토큰을 보내지 않는다 |

## 서버 응답과 앱 모델

| 서버 `category` | 칩 | 아이콘 |
| --- | --- | --- |
| `INQUIRY` | 문의 | 말풍선 |
| `CONCERT_NEWS` | 공연 소식 | 확성기 |
| `TICKET` | 티켓 | 티켓 |
| `ROLE` | (전체만) | 사람 설정 |
| 모르는 값 | (전체만) | 종 |

- `type`(13종)은 공연에서 열 탭을 고를 때만 쓴다. 제목은 서버 `title`이다.
- 모르는 `targetType`이나 `targetId`가 없는 알림은 누르면 읽음만 바꾼다.
- `createdAt`은 시간대 표기 없는 서울 시간이다. 앱은 `+09:00`으로 읽어 기기 시간대로 보인다 (`seoulDateTime`).

## 알림 종류별 이동

알림 목록, OS 푸시, 앱 사용 중 배너가 같은 규칙을 쓴다 (`NotificationTargetTypeDto.toModel` → `notificationTargetPath`). 서버 develop(8c8109e9)의 알림 생성 코드와 대조했다 (2026-12-22).

| `type` | 서버 대상 | 여는 화면 |
| --- | --- | --- |
| `NOTICE_POSTED`, `COMMENT_POSTED` | `CONCERT` | 공연 → 피드 탭 |
| `SCHEDULE_CREATED` | `CONCERT` | 공연 → 일정 탭 |
| `ACCOUNT_OWNER_ASSIGNED`, `NOTIFY_APPLICANTS_REMINDER` | `CONCERT` | 공연 → 티켓 관리 탭 |
| `CONCERT_INFO_UPDATED`, `CONCERT_INVITED`, 모르는 종류 | `CONCERT` | 공연 → 정보 탭 |
| `REFUND_REQUESTED`, `TICKET_CANCELED` | `TICKET_APPLICATION` | `/tickets/bookings/:bookingId`에서 공연을 찾아 티켓 관리 탭 |
| `LEADER_DELEGATED`, `CONCERT_TEAM_REMOVED` | `BAND` | 밴드 |
| `INQUIRY_RECEIVED` | `CHAT_ROOM` | 채팅방 |
| `CONCERT_DELETED` | 없음 | 이동하지 않는다 (공연이 이미 없다) |

- 티켓 신청 알림은 신청 ID만 온다. 앱은 내 공연(진행 중 → 지난 공연)의 취소된 신청 명단에서 그 ID를 찾는다 (`app/ticket_booking_redirect.dart`). 티켓 페이지가 없거나 볼 수 없는 공연은 건너뛴다. 신청 페이지를 다시 만들어 이전 신청이 명단에 없거나 공연이 삭제됐으면 찾지 못했다고 안내한다.
- 공지·댓글·일정은 서버가 글·일정 ID를 주지 않아 해당 탭까지만 연다.

## 푸시 `data` (BE 가이드 3-1)

```json
{
  "notification": { "title": "겨울 합동공연 새 공지가 올라왔어요", "body": "리허설 장소 공지" },
  "data": { "type": "NOTICE_POSTED", "notificationId": "101", "targetType": "CONCERT", "targetId": "12" }
}
```

- 값은 모두 문자열이다. 이동 대상이 없으면 `targetType`·`targetId` 키가 없다 (`NotificationPushDto`).
- 새 채팅 메시지는 푸시로만 전송되어 `notificationId`가 없다. 누르면 알림 목록의 읽음 API를 호출하지 않고 `targetId`에 해당하는 방을 연다.
- Android: 서버가 채널을 지정하지 않아 `AndroidManifest.xml`의 `default_notification_channel_id`(`highfive_default`)로 받는다. 채널은 `MainActivity`가 중요도 높음으로 만든다(배너가 뜬다).
- 설정 토글과 서버 값: 채팅 메세지 = `chatEnabled`, 초대 및 합류 = `inviteEnabled`, 공연 일정 및 공지 = `concertEnabled`, 입금 확인 / 환불 요청 = `ticketEnabled`.

## 채팅방 안에서 새 메시지를 받으면

[서버의 채팅 푸시](https://github.com/JECT-Study/highfive-5th-Server/blob/develop/src/main/java/com/ject/highfive/chat/service/ChatMessagePushNotifier.java)는 공연방에서 공연명, 문의방에서 상대 밴드명을 제목으로 보낸다. 본문은 메시지 내용이고 공연방은 앞에 보낸 밴드 이름을 붙인다. `type=CHAT_MESSAGE`, `targetType=CHAT_ROOM`이고 `targetId`가 현재 방과 같으면 배너를 띄우지 않는다. 참여자 패널을 연 상태도 같은 방으로 본다. 배너가 먼저 뜬 뒤 해당 방에 들어가거나 로그아웃하면 닫는다.

다른 방에서 온 알림이나 수락 안내는 계속 표시한다. 화면 위에 떠서 입력창을 가리지 않는다. 같은 방의 배너를 생략해도 메시지함과 빈 방의 내역은 계속 갱신한다. 서버의 알림 설정과 백그라운드 푸시, 푸시를 눌러 이동하는 동작은 바뀌지 않는다.

## 방별 알림 끄기 (JECT-157)와의 관계

메시지함·채팅방의 "알림 끄기"는 2026-12-10부터 서버(`PATCH /chat-rooms/{roomId}/notification`)에 사람마다 저장된다. 서버가 끈 방의 새 메시지 알림을 보내지 않고, 앱은 방 상세·메시지함의 `muted`로 메뉴 이름과 알림 꺼짐 표시를 정한다. 알림 목록 화면은 지금처럼 서버가 주는 그대로 보인다(2026-12-09 결정). 이전 버전이 이 기기에 저장한 설정은 옮기지 않는다.

## Firebase

- 프로젝트 `highfive-514104`. 앱 4개(Android·iOS × dev·prod) 값은 `lib/app/env.dart`의 `firebaseOptions`에 있다. 네이티브 설정 파일(google-services.json, GoogleService-Info.plist)은 두지 않는다.
- APNs 인증 키는 Firebase 콘솔에 올렸다. 개발·프로덕션 칸 **둘 다** 필요하다. Release(Ad Hoc·TestFlight) 빌드는 프로덕션 APNs를 써서, 개발 칸에만 있으면 오류 없이 푸시가 오지 않는다 (2026-12-09 프로덕션 칸 추가).
- `firebase_messaging` 16.x를 쓴다. 17.x는 FCM 토큰 대신 Firebase Installation ID(FID) 직접 전송으로 바뀌어 BE 발송 방식과 함께 정해야 한다.
- iOS는 Push Notifications(`Runner.entitlements`의 `aps-environment`)와 Background Modes `remote-notification`을 켰다. Android 13+는 `POST_NOTIFICATIONS` 권한을 쓴다.

## 테스트하는 법

- Firebase 콘솔 > Messaging > 새 캠페인 > 알림: 대상 앱을 dev 앱으로 고르면 토큰 없이 팀 기기에 보낼 수 있다. 앱이 꺼져 있으면 OS 배너 → 누르면 알림 화면, 켜져 있고 로그인했으면 화면 위 배너를 4초 동안 보이고 목록·종 점을 다시 읽는다. 보고 있는 채팅방의 새 메시지는 배너를 생략한다. 이 푸시는 서버 목록에 쌓이지 않는다.
- 서버 끝까지: 다른 계정으로 내 공고에 문의하는 등 알림을 만드는 동작을 하면 푸시·목록·종 점이 함께 바뀐다.

## BE·기획에 물어볼 것

- **방별 알림 끄기**: 2026-12-10 서버 저장으로 반영했다. 끈 방의 새 메시지 푸시가 실제로 오지 않는지 개발 서버 실계정으로 확인한다.
- **티켓 신청(`TICKET_APPLICATION`) 대상**: 가이드는 해당 신청의 티켓 관리 화면을 열라고 하지만, 티켓 API는 모두 공연 ID가 필요하다(`/concerts/{concertId}/ticket-page/bookings/...`). 지금은 앱이 내 공연의 취소 명단을 차례로 조회해 찾는다. 알림에 공연 ID(`concertId`)를 함께 주면 이 조회를 없애고 바로 연다.
- **글·일정 바로 열기**: 공지·댓글 알림에 피드 글 ID, 일정 알림에 일정 ID를 함께 주면 탭 대신 그 글과 일정을 바로 연다.
- **실제 푸시 발송**: dev 서버의 Firebase 서비스 계정 키는 앱과 같은 프로젝트 `highfive-514104`여야 한다. 앱은 네이티브 설정 파일 없이 `env.dart`의 값으로 이 프로젝트에 붙는다.
- 설정의 공지사항은 연결할 화면·API가 없어 "준비 중"이다.
- 설정 화면 Figma 프레임 링크가 없어 `NotificationSettingRow`와 머리글(Caption) 조합으로 만들었다. 홈 종 점도 Figma에 없다.
