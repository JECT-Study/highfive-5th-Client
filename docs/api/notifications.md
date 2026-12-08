# 알림·푸시 (JECT-205)

2026-12-03·2026-12-06 dev Swagger(`https://dev-api.highfive-app.link/swagger-ui/index.html`)에는 알림 목록·읽음·푸시 토큰·알림 설정 API가 없다. 앱은 아래처럼 서버 없이 먼저 만들고, API가 생기면 Repository 구현만 바꾼다.

## 앱이 하는 일

| 기능 | 지금 | API가 생기면 |
| --- | --- | --- |
| 알림 화면 `/notifications` | 로그인 세션마다 메모리 목록(`SessionNotificationRepository`). 앱이 켜져 있을 때 받은 푸시와 눌러서 연 푸시만 쌓인다. 계정이 바뀌면 비운다 | 목록·읽음·모두 읽음 API 구현으로 교체 |
| dev 예시 알림 | `--flavor dev --dart-define=MOCK_NOTIFICATIONS=true`이면 종류마다 하나씩 합성 알림을 보인다 | 그대로 둔다 |
| 푸시 토큰 등록 | 로그인 뒤 FCM 토큰을 받지만 서버로 보내지 않는다(`PendingPushTokenRepository`). 로그아웃하면 해제를 부르고 기기 토큰을 삭제한다 | 등록·해제 API 호출 |
| 설정 > 알림 토글 | 이 기기(SharedPreferences)에만 저장. 서버는 모른다 | 설정 API로 저장, 보낼지 말지는 서버가 판단 |
| 채팅방·메시지함 > 방별 알림 | 이 기기의 보안 저장소에 계정별로 저장. 앱을 사용 중일 때 음소거한 방의 새 메시지·문의 푸시를 앱 내 알림 목록에서 제외한다. 다른 기기와 OS 알림에는 적용되지 않는다. | 서버가 사용자·방별 설정을 저장하고 푸시를 보내기 전에 확인 |
| 알림 허용 팝업 | 로그인 성공 뒤 로그인 화면에 머문 채 한 번 묻는다. 답한 뒤 새 사용자는 약관 동의 시트, 그다음 홈·온보딩으로 간다. 허용이면 OS 권한 창, 나중에·거부면 푸시 끔(설정에서 다시 켤 수 있다) | 같음 |
| 푸시를 누르면 | 알림 화면을 연다. 로그인 전이면 로그인 뒤 연다 | 같음 |

## Firebase

- 프로젝트 `highfive-514104`. 앱 4개(Android·iOS × dev·prod) 값은 `lib/app/env.dart`의 `firebaseOptions`에 있다. 네이티브 설정 파일(google-services.json, GoogleService-Info.plist)은 두지 않는다.
- APNs 인증 키는 Firebase 콘솔에 올렸다.
- `firebase_messaging` 16.x를 쓴다. 17.x는 FCM 토큰 대신 Firebase Installation ID(FID) 직접 전송으로 바뀌어 BE 발송 방식과 함께 정해야 한다.
- iOS는 Push Notifications(`Runner.entitlements`의 `aps-environment`)와 Background Modes `remote-notification`을 켰다. Android 13+는 `POST_NOTIFICATIONS` 권한을 쓴다.

## BE에 제안하는 푸시 형식

앱이 지금 이렇게 읽는다. 바뀌면 `notificationFromPush`(`features/notifications/data/repositories/notification_repository.dart`)만 고친다.

```json
{
  "notification": { "title": "새 문의", "body": "오프비트가 소음공장 합동공연 공고에 문의했어요." },
  "data": { "type": "inquiry", "notificationId": "123", "roomId": "42" }
}
```

| `data.type` | 화면 제목 | 칩 | 받는 사람 (기획서) |
| --- | --- | --- | --- |
| `concertUpdated` | 공연 정보 변경 | 공연 소식 | 참여 팀 멤버 전원 |
| `notice` | 새 공지 | 공연 소식 | |
| `comment` | 새 댓글 | 공연 소식 | |
| `schedule` | 새 일정 | 공연 소식 | |
| `bandJoined` | 밴드 합류 | 공연 소식 | |
| `inquiry` | 새 문의 | 문의 | |
| `chatMessage` | 새 채팅 메시지 | (전체만) | 해당 채팅방 수신자 |
| `ticketCanceled` | 티켓 취소 | 티켓 | 공연 주최 대표자, 계좌 주인 |
| `leaderDelegated` | 대표자 위임 | (전체만) | 새 대표자 |
| `accountOwnerAssigned` | 계좌 주인 지정 | (전체만) | 지정된 사람 |

모르는 `type`은 "새 공지"로 보인다. `notificationId`가 같으면 한 번만 쌓는다.
방별 설정을 적용하려면 `inquiry`와 `chatMessage`에 채팅방의 `roomId`를 함께 보낸다. 방 번호가 없는 알림과 다른 종류의 알림은 그대로 표시한다. 알림을 눌러 연 경우에도 해당 알림을 열 수 있다.

## BE·기획에 물어볼 것

- 토큰 등록·해제 API (로그인 뒤, 토큰이 바뀔 때, 로그아웃할 때 부른다). 한 계정 여러 기기 허용 여부.
- 알림 목록·읽음·모두 읽음 API. 목록이 생기면 알림 화면을 서버 목록으로 바꾼다.
- 알림 설정 API. 채팅방별 알림 끄기, 두 팀에 속했을 때 팀별 발송은 서버가 판단한다.
- "새 채팅 메시지"는 전체 목록에 보인다. 초대 알림의 유형·표시는 서버와 협의가 필요하다.
- 역할 알림(대표자 위임·계좌 주인 지정)은 Figma 칩이 없어 전체에서만 보인다.
- 설정의 공지사항은 연결할 화면·API가 없어 "준비 중"이다. 이용약관·개인정보 처리방침·문의하기·탈퇴하기·로그인 계정은 JECT-207에서 연결했다 (`docs/api/account-withdraw.md`).
- 설정 화면 Figma 프레임 링크가 없어 `NotificationSettingRow`와 머리글(Caption) 조합으로 만들었다.
