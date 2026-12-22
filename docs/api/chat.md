# 문의·공연 채팅 연동 가이드 (JECT-82)

공고·밴드 프로필 문의와 합동공연 채팅방에 같은 메시지 API를 사용합니다. 메시지는 REST로 보내고, 실시간 수신은 WebSocket으로 합니다. 아래 계약은 2026년 12월 3일 개발 서버 기준입니다. [개발 서버 Swagger](https://dev-api.highfive-app.link/swagger-ui/index.html)

## 전체 흐름

| 방 종류 | 구분 | 참여 밴드와 참가 결정 |
| --- | --- | --- |
| 공고 문의 | `INQUIRY`, `recruitPostId` 있음 | 공고 밴드와 문의 밴드. 공고 밴드 대표자가 수락하면 문의 팀이 공연에 합류합니다. 첫 팀 합류 때 공연 채팅방이 생깁니다. |
| 밴드 프로필 문의 | `INQUIRY`, `recruitPostId: null` | 프로필 밴드와 문의 밴드. 참가 결정이 없고 A→B와 B→A 문의는 별개 방입니다. |
| 공연 채팅 | `CONCERT`, `concertId` 있음 | 주최 팀을 포함한 참여 팀 전체. `recruitPostId`, `targetBand`, `inquirerBand`, `inquiryStatus`는 null입니다. |

- 참여 밴드 멤버는 방을 볼 수 있고 메시지는 각 밴드의 현재 대표자만 보낼 수 있습니다. `myBandIds`는 내 소속 밴드를 뜻합니다. 전송·참가 결정 권한은 상세의 `canWrite`·`canAnswer`로 확인합니다.
- 방 상세의 `participantBands`는 문의방의 양쪽 밴드 또는 공연 라인업 순서의 참여 밴드를 담습니다. 개별 팀원 이름·인원은 이 응답에서 제공하지 않습니다. 공연방 참여자 패널을 열면 참여 팀 각각의 `GET /api/v1/bands/{bandId}`에서 현재 멤버의 닉네임과 대표자 여부를 조회합니다. 모든 팀의 명단을 받은 뒤 사용자 ID 기준의 고유 인원을 표시합니다. 일부 팀의 조회에 실패하면 그 팀만 다시 시도할 수 있습니다.
- 모든 REST 응답은 기존과 같은 `ApiResponse` 형식(`status`, `code`, `message`, `data`)입니다.

## REST API

모든 요청에 `Authorization: Bearer {액세스 토큰}`이 필요합니다. 상세 스키마는 Swagger의 **채팅** 태그에 있습니다.

| 기능 | 요청 | 설명 |
|---|---|---|
| 문의하기 | `POST /api/v1/chat-rooms/inquiries` | 본문 `{recruitPostId, bandId}`. `bandId`는 내가 대표자인 밴드. 새 방이면 201, 이미 문의한 공고면 200으로 기존 방을 돌려줍니다. 둘 다 `data.chatRoomId`로 이동하면 됩니다. |
| 밴드에 문의하기 | `POST /api/v1/chat-rooms/band-inquiries` | `{targetBandId, bandId}`를 보냅니다. 두 ID는 각각 상대 밴드와 내가 대표인 발신 밴드입니다. 기존 방은 200, 새 방은 201이며 둘 다 응답의 `chatRoomId`로 이동합니다. |
| 메시지함 | `GET /api/v1/chat-rooms?tab=ALL&page=1&size=20` | `ALL`·`RECEIVED`·`SENT`·`CONCERT`를 최근 활동순으로 조회합니다. 공연방 제목은 `concertTitle`로 표시하며 `direction`과 `counterpartBand`는 null입니다. |
| 방 상세 | `GET /api/v1/chat-rooms/{roomId}` | 방 종류, 참여 밴드, 현재 권한, `myLastReadMessageId`(처음 읽으면 null)를 받습니다. |
| 공연에서 방 열기 | `GET /api/v1/chat-rooms/concerts/{concertId}` | 방 상세와 같은 응답입니다. 응답의 `chatRoomId`로 이동·구독합니다. 첫 팀 합류 전에는 `CHAT_001`이므로 공연에 머물며 안내합니다. |
| 방 나가기 | `POST /api/v1/chat-rooms/{roomId}/leave` | 본문 없이 호출합니다. 나간 방은 새 메시지가 와도 다시 나타나지 않고 다시 열면 403입니다. 상대의 방 상세에는 `counterpartLeft: true`가 오고, 같은 공고·프로필에 다시 문의하면 새 방이 생깁니다. 방 목록과 상세 각각의 `canLeave`로 나가기 노출을 정합니다. 공연일이 끝나기 전에는 서버가 `CHAT_009`로 거절합니다. |
| 읽음 처리 | `PATCH /api/v1/chat-rooms/{roomId}/read` | 본문 `{ "lastReadMessageId": 12 }`. 해당 방의 12번 **메시지까지** 누적으로 읽습니다. 성공 뒤 남은 수는 응답에서 추측하지 않고 메시지함에서 다시 받습니다. |
| 메시지 보내기 | `POST /api/v1/chat-rooms/{roomId}/messages` | 본문 `{content}` (1~1000자). `bandId`는 보내지 않습니다(보내도 무시). 두 팀 모두의 대표자면 서버가 두 팀을 `senderBands`에 담습니다. 금지어면 `MODERATION_001`, 상대가 나간 문의방이면 `CHAT_014`. 성공 시 201과 저장된 메시지를 받습니다. |
| 메시지 조회 | `GET /api/v1/chat-rooms/{roomId}/messages?before=&size=30` | **최신순**으로 옵니다. 화면에는 뒤집어 그리세요. 위로 스크롤하면 `nextCursor`를 `before`로 보냅니다. |
| 수락 | `POST /api/v1/chat-rooms/{roomId}/accept` | 문의 밴드를 공연 참여 팀으로 추가하고 ACCEPTED 시스템 메시지를 돌려줍니다. 이 메시지에 합동공연 페이지 바로가기(`concertId`는 방 상세에 있음)를 붙여 주세요. |
| 거절 | `POST /api/v1/chat-rooms/{roomId}/reject` | REJECTED 시스템 메시지를 돌려줍니다. 수락·거절 모두 상대가 나간 방이면 `CHAT_014`입니다. |
| 신고 | `POST /api/v1/chat-rooms/{roomId}/reports` | 본문 `{reason, detail}`. `reason`은 `SPAM_AD`·`ABUSE_HARASSMENT`·`OBSCENE_VIOLENT`·`IMPERSONATION`·`ETC` 중 하나이고, `ETC`면 `detail`(100자 이하)이 필수입니다. 문의방·공연방 모두 가능하며 신고 시점의 최근 메시지 20개가 운영자에게 함께 전달됩니다. 201로 `reportId`를 돌려줍니다. |
| 차단 | `POST /api/v1/chat-rooms/{roomId}/block` | 문의방 상대 밴드의 현재 대표자를 계정 단위로 차단합니다. 이 방은 내 메시지함에서 사라지고 상대에게는 알리지 않습니다. 방 상세의 `blockTarget`에서 `userId`·`bandId`로 대상을 구분하고 `bandName`·`nickname`을 확인 팝업에 표시합니다. 대상이 없거나 ID가 유효하지 않으면 차단하기를 숨깁니다. |
| 방 알림 끄기·켜기 | `PATCH /api/v1/chat-rooms/{roomId}/notification` | 본문 `{ "muted": true }`. 사람마다 따로 저장되고 방을 볼 수 있는 팀원도 바꿀 수 있습니다. 끈 방도 메시지함에 그대로 보이고 안 읽은 수도 셉니다. 지금 상태는 방 상세·메시지함의 `muted`로 받고, 값이 없으면 켜진 방으로 봅니다. |

### 메시지 형식

메시지 조회의 각 항목, 메시지 보내기·수락·거절의 응답, WebSocket으로 받는 메시지가 모두 같은 형식입니다.

```jsonc
{
  "messageId": 12,
  "chatRoomId": 3,
  "type": "TEXT",              // TEXT | SYSTEM
  "systemType": null,          // SYSTEM일 때 ACCEPTED | REJECTED | LEADER_CHANGED
  "senderUserId": 7,           // SYSTEM이면 null
  "senderBandId": 2,           // 호환용 (보낸 팀 중 첫 번째)
  "senderBands": [            // 보낸 대표자의 팀. 두 팀 모두의 대표자면 두 팀. SYSTEM이면 []
    { "bandId": 2, "name": "블루노트", "profileImageUrl": "https://..." }
  ],
  "senderNickname": "기타왕",
  "senderProfileImageUrl": "https://...",
  "subjectUserId": null,       // 대표자 변경 시 새 대표자
  "subjectBandId": null,       // 대표자가 바뀐 밴드
  "subjectNickname": null,     // 새 대표자의 닉네임
  "content": "안녕하세요",      // SYSTEM이면 null
  "createdAt": "2026-11-29T14:00:00"
}
```

시스템 메시지의 문구는 `systemType`으로 만듭니다. `LEADER_CHANGED`에는 새 대표자 닉네임을 표시하고, 공연방에서는 `subjectBandId`를 `participantBands`와 대조해 해당 밴드 이름도 표시합니다. 이벤트를 받으면 방 상세를 다시 조회해 서버의 새 작성 권한을 적용합니다. 메시지함의 `lastMessage`는 축약 응답이라 `subject*` 값이 없습니다. 목록에는 이름 없는 대표자 변경 안내를 표시합니다.

## WebSocket (STOMP)

| 항목 | 값 |
|---|---|
| 연결 주소 | `ws://localhost:8080/ws` (로컬) · `wss://{dev 도메인}/ws` |
| CONNECT 헤더 | `Authorization: Bearer {액세스 토큰}`, `heart-beat: 10000,10000` |
| 구독 | `/topic/chat-rooms/{roomId}` · 채팅방에 들어갈 때 구독, 나갈 때 해제 |
| 보내기 | REST로만 보냅니다. STOMP SEND는 서버가 거부합니다. |

> **heart-beat를 꼭 보내 주세요**
> CONNECT에서 `heart-beat: 10000,10000`을 요청해야 서버가 10초마다 heartbeat를 보냅니다. 없으면 dev 서버의 Nginx가 메시지가 없는 연결을 60초 뒤에 끊습니다.

### 연결 예시 (@stomp/stompjs)

```js
const client = new Client({
  brokerURL: 'wss://{dev 도메인}/ws',
  connectHeaders: { Authorization: `Bearer ${accessToken}` },
  heartbeatIncoming: 10000,
  heartbeatOutgoing: 10000,
  onConnect: () => {
    subscription = client.subscribe(`/topic/chat-rooms/${roomId}`, (frame) => {
      const message = JSON.parse(frame.body);   // 위 메시지 형식
      if (!rendered.has(message.messageId)) render(message);
    });
  },
  onStompError: (frame) => {
    const code = frame.headers.message;       // 예: AUTH_002
    if (code === 'AUTH_002') refreshTokenAndReconnect();
  },
});
client.activate();
```

### 주의할 점

- **중복 메시지**: 내가 REST로 보낸 메시지도 구독으로 한 번 더 옵니다. `messageId`로 중복을 걸러 주세요.
- **재연결 후**: 끊긴 동안 온 메시지는 WebSocket으로 다시 오지 않습니다. 다시 연결하면 메시지 조회 API로 빈 곳을 채워 주세요.
- **오류**: 서버는 ERROR 프레임의 `message` 헤더에 에러 코드를 넣고 연결을 닫습니다. `AUTH_002`(토큰 만료)면 토큰을 재발급한 뒤 다시 연결하세요.
- **토큰 만료 중 연결**: 토큰은 연결할 때만 확인합니다. 연결 중에 만료돼도 끊기지 않지만, 다시 연결할 때는 새 토큰이 필요합니다.

## 에러 코드

| 코드 | 상태 | 언제 |
|---|---|---|
| `CHAT_001` | 404 | 채팅방이 없음. 첫 팀 합류 전 공연방 조회도 포함 |
| `CHAT_002` | 400 | 우리 밴드의 공고에 문의함 |
| `CHAT_003` | 409 | 이미 수락 또는 거절한 문의 |
| `CHAT_004` | 400 | 마감되었거나 문의할 수 없는 공고 |
| `CHAT_006` | 409 | 같은 문의가 동시에 들어옴. 다시 요청하면 기존 방을 받습니다 |
| `CHAT_007` | 400 | 읽음 위치로 보낸 메시지 ID가 해당 방의 메시지가 아님 |
| `CHAT_008` | 400 | 밴드 프로필 문의방·공연방에 수락 또는 거절 요청 |
| `CHAT_009` | 400 | 공연이 끝나기 전에 공연방에서 나가려고 함 |
| `CHAT_010` | 400 | 공연 채팅방을 차단하려고 함 |
| `CHAT_011` | 400 | 차단할 수 없는 상대 |
| `CHAT_012` | 400 | 내가 차단한 상대에게 문의·수락함 |
| `CHAT_013` | 400 | 나를 차단한 상대에게 문의·수락함 |
| `CHAT_014` | 409 | 상대가 문의방을 나갔는데 보내기·수락·거절함 |
| `MODERATION_001` | 400 | 메시지에 금지어가 들어 있음 |
| `REPORT_001` | 400 | 기타(`ETC`) 신고에 내용이 없음 |
| `BAND_004` | 404 | 밴드 프로필 문의 대상이 없거나 삭제됨 |
| `RECRUIT_001` | 404 | 공고가 없음 |
| `CONCERT_001` | 404 | 수락하려는데 공연이 삭제됨 |
| `AUTH_005` | 403 | 권한 없음 (대표자가 아님, 방의 밴드 멤버가 아님) |
| `AUTH_001~003` | 401 | 토큰 없음 · 만료 · 잘못됨 (REST와 WebSocket 공통) |
| `COMMON_004` | 400 | 입력값 오류 (빈 메시지, 1000자 초과 등) |

## 두 계정으로 공고 문의 확인

2026년 12월 3일 기준, 문의에 사용하는 밴드는 로그인한 계정이 대표자인 밴드다. 각 계정에서 `GET /api/v1/users/me/bands`의 `role`이 `LEADER`인 항목을 확인한다. [개발 서버 Swagger](https://dev-api.highfive-app.link/swagger-ui/index.html)

1. 첫 계정에서 대표 밴드를 골라 합동공연을 만들고 공고를 게시한다.
2. 두 번째 계정에서 그 공고를 열고 자신이 대표인 다른 밴드로 문의한다.
3. 두 계정이 메시지를 주고받고 첫 계정에서 문의를 수락한다. 수락된 방에서 같은 공연을 열 수 있는지 확인한다.

## 두 계정으로 밴드 문의 확인

1. 서로 다른 두 밴드의 대표 계정을 준비합니다. 각 계정의 소속과 역할은 `GET /api/v1/users/me/bands`로 확인합니다.
2. 팀 모집의 팀 목록·검색 결과 또는 공연 정보의 참여 밴드 프로필에서 상대에게 문의합니다. 메시지함에서 두 계정이 같은 방의 대화를 볼 수 있어야 합니다.
3. 밴드 프로필 문의는 공고 없이 시작합니다. 개발 서버 명세에 따라 `inquiryStatus`와 `recruitPostId`가 null인 방에는 메시지 입력 권한만 적용합니다. 참가 수락·거절과 공연 합류는 공고 문의에서 확인합니다.

## 대표자 변경과 공연방 실계정 QA

아래 절차는 테스트용 계정과 공연으로 확인할 항목입니다. 합성 API 응답이나 로컬 소켓으로 수행한 자동 테스트와 실계정 확인 결과는 별도로 기록합니다.

1. 첫 팀 합류 전에는 공연 상세의 채팅 바로가기가 안내를 보여주는지 확인합니다. 주최 측이 공고 문의를 수락한 뒤에는 같은 공연의 바로가기와 메시지함 ‘공연 채팅’ 탭에서 같은 방이 열려야 합니다.
2. 합류한 밴드의 일반 멤버가 공연 채팅을 읽을 수 있고, 대표자만 메시지를 보낼 수 있는지 확인합니다. 해당 공연일에 ‘나가기’가 숨겨지고 서버가 허용한 종료 공연에서만 ‘나가기’가 나타나는지도 확인합니다.
3. 테스트 밴드에서 대표자를 위임한 뒤, 문의방과 공연방에 새 대표자 안내가 한 번 뜨는지 확인합니다. 열린 방에서 이전 대표자는 작성 권한을 잃고 새 대표자는 메시지를 보낼 수 있어야 합니다.

## 연동 체크리스트

- [ ] 문의하기 응답이 200이어도 같은 방으로 이동
- [ ] 메시지 조회 결과를 뒤집어서 그리기, 위로 스크롤하면 `before`로 이전 메시지
- [ ] `canWrite`가 false면 입력창 대신 안내. `counterpartLeft`가 true면 "상대가 채팅방을 나갔어요", 아니면 "대표자만 메시지를 보낼 수 있어요"
- [ ] 메시지 보내기에 `bandId`를 보내지 않고, 보낸 팀은 `senderBands`로 표시
- [ ] `canAnswer`가 true인 공고 문의에서만 수락·거절 버튼
- [ ] 목록과 상세 각각의 `canLeave`로 나가기 노출
- [ ] 대표자 변경 시스템 메시지를 받으면 새 대표자를 표시하고 방 권한 재조회
- [ ] CONNECT에 `heart-beat: 10000,10000`
- [ ] `messageId`로 중복 제거, 재연결 후 REST로 빈 곳 채우기
- [ ] ERROR 프레임 `AUTH_002`면 토큰 재발급 후 재연결

---

## 앱 연결 (apps/mobile)

위 내용은 BE 연동 가이드(JECT-82)와 2026-12-03 개발 서버 Swagger의 채팅 계약을 반영한다. 아래는 앱이 이 계약을 어떻게 쓰는지다.
실제 배포 스키마는 dev Swagger(`/v3/api-docs`, 태그 채팅)가 기준이다.

| 층 | 파일 | 하는 일 |
| --- | --- | --- |
| DTO | `features/chat/data/dto/chat_dto.dart` | 응답 `data` 모양 그대로 |
| Service | `data/services/chat_service.dart` | 채팅 REST 호출, 오류는 `AppException` |
| Service | `data/services/chat_socket.dart` · `stomp_chat_socket.dart` | STOMP 연결 하나 (`stomp_dart_client`). CONNECT `Authorization`·`heart-beat: 10000,10000`, 받기 전용 |
| Repository | `data/repositories/chat_realtime.dart` | 연결·재연결·재구독·토큰 만료 처리 |
| Repository | `data/repositories/remote_chat_repository.dart` | `ChatRepository` 실서버 구현. 캐시·중복 제거·빈 곳 채우기·오류 → 화면 상태 |
| app | `app/di.dart` · `app/chat_composition.dart` | 로그인 세션마다 저장소 하나를 만들고 로그아웃·계정 전환·만료에서 폐기 |

- 기본 연결은 실서버다. `--flavor dev --dart-define=CHAT_FAKE=true`일 때만 fake 세션(`FakeChatStore`)으로 바뀐다. fake 계약은 [JECT-155-chat.md](./JECT-155-chat.md).
- 소켓 주소는 `AppEnv.chatSocketUrl` (API와 같은 호스트의 `/ws`).
- 방 상세 조회가 입장 권한을 확인하면 `/topic/chat-rooms/{roomId}`를 구독하고 나가면 해제한다. 열린 방이 없으면 연결을 닫는다.
- 공고·밴드 문의 생성은 방만 열고 본문을 보내지 않는다. 방에서 보내기 버튼이나 키보드의 보내기를 누르면 같은 전송 명령을 한 번 호출한다. 전송에 실패하면 작성한 글을 남기고, 미전송 글이 있는 문의방에서 뒤로 갈 때는 버릴지 확인한다.
- 첫 메시지 저장을 기다리는 사이 방을 닫았다가 다시 열면, 새 구독이 해당 메시지를 아직 받지 못한 경우 최신 내역을 다시 조회한다. 전송 요청을 반복하지 않는다. 세션이 종료되거나 방 접근 권한을 잃으면 이전 응답을 버린다.
- 받는 사람이 방 생성 알림을 먼저 열 수 있다. 채팅 푸시를 받거나 누르면 해당 방이 열려 있고 비어 있을 때만 메시지 목록을 다시 읽는다. 앱 복귀 시에도 열려 있는 빈 방을 확인한다. 구독 중인 메시지함도 새로 읽는다. 푸시 본문을 대화에 넣거나 열지 않은 방을 읽음 처리하지 않는다.
- 연결될 때마다(처음·재연결) 메시지 조회 API로 최신 쪽을 다시 받아 `messageId`로 합친다. 끊긴 동안 한 쪽(30개)보다 많이 왔으면 마지막으로 빠짐없이 조회한 지점까지 `before`로 더 받는다. 먼저 도착한 전송 응답이나 소켓 메시지는 그 기준을 앞당기지 않는다.
- ERROR `AUTH_002`: 방 상세를 REST로 다시 받는다. 이 요청이 만료 응답을 받으면 기존 `AuthInterceptor`가 토큰을 재발급하고, 그 뒤 저장된 새 토큰으로 다시 연결한다. 재발급을 인터셉터 밖에서 따로 하지 않는다 (리프레시 토큰은 한 번 쓰면 바뀌므로 두 번 쓰면 세션이 끊긴다).
- ERROR `AUTH_001`·`AUTH_003`: `SessionExpiry`로 알려 로그아웃한다.
- 그 밖의 끊김: 1초에서 시작해 두 배씩, 최대 30초 간격으로 다시 연결한다.
- 세션을 닫으면 해당 세션의 채팅 HTTP 요청도 취소한다. 인증 재시도와 채팅 스트림은 그 뒤 이전 세션의 데이터를 전달하지 않는다. 채팅 요청·응답 본문은 디버그 로그에 남기지 않는다.

### 오류 코드 → 화면 상태

| 코드 | `ChatFailure` | 처리 |
| --- | --- | --- |
| `CHAT_001` | `roomMissing` | 채팅방을 찾지 못했다고 안내 |
| `CHAT_002` | `ownPost` | 우리 밴드 공고에는 문의할 수 없다고 안내 |
| `CHAT_003` | `decisionConflict` | 이미 처리됐다고 안내하고 방을 다시 받아 지금 결과를 보여 준다 |
| `CHAT_004` | `postClosed` | 마감·문의 불가 안내 |
| `CHAT_006` | `inquiryBusy` | 한 번 자동으로 다시 요청해 기존 방을 받는다. 그래도 실패하면 안내 |
| `CHAT_007` | `invalidReadPosition` | 읽음 요청이 거절됨. 서버에서 확인된 읽음 위치를 유지 |
| `CHAT_008` | `notAnswerable` | 참가 결정을 지원하지 않는 방임을 안내 |
| `CHAT_009` | `concertNotEnded` | 공연이 끝난 뒤에 나갈 수 있다고 안내. 방을 목록에 유지 |
| `CHAT_010`·`CHAT_011` | `notBlockable` | 이 방에서는 차단할 수 없다고 안내하고 방에 머문다 |
| `CHAT_012` | `blockedByMe` | 차단한 상대에게는 문의할 수 없다고 안내 |
| `CHAT_013` | `blockedByCounterpart` | 차단 사실을 드러내지 않고 지금은 문의를 주고받을 수 없다고 안내 |
| `CHAT_014` | `counterpartLeft` | 방 상세를 다시 받아 `counterpartLeft`로 입력창을 닫는다. Figma(1190:10520)대로 전송 버튼 없는 비활성 입력창에 "메세지를 보낼 수 없는 채팅방이에요."를 보인다. 입력한 글은 보내지 않는다 |
| `MODERATION_001` | `forbiddenWord` | 보낸 글을 입력창에 남기고 테두리를 빨갛게 표시한 뒤 "사용할 수 없는 단어가 포함돼 있어요" 안내를 띄운다 (Figma 2640:33091). 글을 고치면 오류 표시를 끈다 |
| `REPORT_001` | `reportDetailRequired` | 기타 사유의 내용을 입력하라고 안내. 앱은 내용이 비면 제출 버튼을 끄고 요청하지 않는다 |
| `BAND_004` | `bandMissing` | 문의할 밴드를 찾을 수 없다고 안내 |
| `RECRUIT_001` | `postMissing` | 공고를 찾지 못했다고 안내 |
| `CONCERT_001` | `concertMissing` | 공연이 삭제되어 수락할 수 없다고 안내 |
| `AUTH_005` | `forbidden` | 권한 없음 안내 |
| `AUTH_001`·`AUTH_003`·`AUTH_004` | `sessionEnded` | 세션 종료 안내 (로그아웃은 `SessionExpiry`가 한다) |
| `COMMON_004` | `invalidInput` | 공통 입력 오류 안내. 앱이 전송 전에 직접 확인한 빈 메시지·1000자 초과는 각각 별도 안내 |
| 연결 실패·시간 초과 | `offline` | 인터넷 연결 안내와 다시 시도 |
| 그 밖 | (원래 오류) | 일반 안내와 다시 시도 |

### 공고와 공연 화면 연결

- 다른 팀의 열린 공고나 밴드 프로필에서 문의하기를 누르면 현재 계정의 대표 밴드가 하나일 때 그 밴드로 바로 문의한다. 대표 밴드가 둘 이상이면 발신 밴드를 고른다. 새 방(201)과 기존 방(200) 모두 반환된 `chatRoomId`로 연다. 개발용 샘플 공고는 실제 문의 요청을 보내지 않는다.
- 문의를 수락한 방의 결과 카드에서 현재 합류 상태를 다시 확인하고 `concertId`의 공연 상세를 연다. 데모 방의 수락 카드는 데모 화면으로 이어진다.
- 문의 생성 실패 시 서버 코드로 대표 권한(`AUTH_005`), 자기 밴드 공고(`CHAT_002`), 마감(`CHAT_004`)을 구분한다.
- 공연 상세에서 채팅을 열 때는 해당 공연의 전용 조회 API로 방 ID를 받는다. 공연 ID를 채팅방 ID로 간주할 수 없다.

### 대화 화면의 안내와 날짜

- 문의방·공연방 모두 날짜가 바뀐 첫 메시지 위에 그 날짜를 한 번 보인다. `createdAt`을 기기 시간대로 바꿔 나눈다.
- 입력창 위에는 안내를 고정하지 않는다. 대표자에게 확정 내용을 기록하라는 안내는 공연방의 첫 안내에 붙이고, 보낼 수 없는 팀원에게는 입력창 자리에 읽기 전용 한 줄만 보인다.
- 상대가 읽었는지는 표시하지 않는다. 방 상세는 `myLastReadMessageId`만, 메시지는 읽은 사람 정보 없이 온다. 표시하려면 서버가 참여자별 마지막 읽은 메시지 ID와 그 변경 이벤트를 줘야 한다.

### 메시지함과 읽음 처리

- 공연방은 앱이 활성 상태이고 화면에 메시지가 보이면 그중 가장 큰 메시지 ID까지 누적 읽음 처리한다. 첫 노출은 즉시 보내고, 이후 노출은 2초 단위로 묶는다. 방을 닫을 때 같은 로그인 세션에 남은 마지막 노출까지 보내며, 로그아웃하면 대기 중인 요청을 버린다. 최신 대화가 보이면 이전 페이지를 열지 않아도 읽음 위치가 올라간다. 메시지를 받아 두기만 한 경우에는 전송하지 않는다.
- 서버 메시지함은 `unreadCount`가 양수인 방에만 기존 숫자 배지를 표시한다. 내 작성 메시지는 제외하고 시스템 메시지는 포함한 사용자별 개수다. 0은 읽을 메시지가 없다는 뜻이고, 누락·null은 모른다는 뜻이다. 둘 다 배지를 표시하지 않는다. fake 세션은 로컬 읽음 위치를 사용한다.
- 문의방은 앱이 활성 상태이고 그 방이 실제로 보일 때만 읽음을 기록한다. 거절 메시지는 말풍선 대신 결과 카드의 노출을 본다. 서버에 마지막으로 확인된 위치부터 메시지가 **하나도 빠짐없이 보인 구간**만 전송한다. 메시지 ID가 연속 숫자일 필요는 없지만, 중간 페이지나 화면에서 안 본 행을 건너뛸 수는 없다.
- 네 탭 모두 서버에 선택한 `tab`을 보내고 다음 페이지에도 같은 값을 쓴다. 선택한 탭별로 구독하므로 먼저 연 탭의 느린 응답이 새 탭을 덮지 않는다. 메시지함 복귀, 문의 생성, 방 나가기, 읽음 처리 완료 후 현재 목록을 다시 조회한다.
- 이전 형식의 문의 응답에 `participantBands`가 없으면 `targetBand`와 `inquirerBand`로 두 팀을 표시한다. `canLeave`가 생략된 문의방은 기존 나가기를 유지하고, 공연방은 서버가 명시적으로 허용할 때만 나갈 수 있다.
- 방 나가기는 서버 성공 후 메시지함으로 돌아간다. 일반 뒤로가기는 화면만 닫는다.

### 확인이 필요한 가정

- 시각(`createdAt`, `lastActivityAt`)에 시간대 오프셋이 없다. 앱은 기기 현지 시각으로 읽는다.
- 메시지 `messageId`가 방 안에서 시간순으로 커진다고 본다 (`before` 커서와 같은 기준).
- 사용자가 문의방의 양쪽 밴드에 속한 경우에도 서버가 반환한 `direction`을 따른다.
- 여러 방 나가기는 기존 방별 나가기 요청을 사용한다. 방별 푸시 발송 여부는 서버 연동이 필요하다.
- 현재 서버는 팀이 공연에서 빠지면 다음 REST 요청과 새 구독에서 접근을 거절한다. 기존 소켓 구독을 즉시 종료하는 처리는 서버 후속 작업이다.

### 메시지함·채팅방 더보기 (2026-12-08)

| 화면 조작 | 현재 앱·서버 동작 |
| --- | --- |
| 메시지함에서 한 방을 왼쪽으로 밀기 | `canLeave`인 행에서 나가기 버튼이 열린다. 확인 후 그 방의 `POST /leave`를 한 번 호출한다. |
| 메시지함 → 채팅 편집 | 선택한 각 방의 권한을 다시 확인하고 순차적으로 나간다. 일부가 실패하면 완료된 방을 제외하고 목록을 다시 확인할 수 있다. |
| 메시지함 → 채팅 알림 설정 또는 방 안 더보기 → 알림 끄기·켜기 | 고른 방마다 `PATCH /notification`을 순서대로 보낸다(여러 방을 한 번에 바꾸는 API는 없다). 성공하면 메시지함을 다시 받아 이름 옆 알림 꺼짐 아이콘과 회색 안 읽은 수로 표시한다(Figma 1502:12983). 일부 방만 실패하면 실패한 방만 선택된 채로 다시 시도하게 한다. 이전 버전이 기기에 저장한 설정은 옮기지 않는다. (2026-12-10 반영) [알림과의 관계](./notifications.md#방별-알림-끄기-ject-157와의-관계) |
| 문의방·공연방 → 신고하기 | 사유를 하나 고르고(기타는 100자 이하 내용 필수) "신고 제출"을 누르면 `POST /reports`로 접수하고 "신고가 접수됐어요." 안내를 띄운다. 시트 구성은 Figma 신고 시트(2654:45300)를 따른다. (2026-12-10 반영) |
| 문의방 → 차단하기 | 방 상세의 `blockTarget`에서 대표자와 밴드 ID를 확인할 수 있을 때만 보인다. 확인 팝업(Figma 2614:35196) 뒤 `POST /block`에 성공하면 "차단했어요." 안내 후 메시지함으로 돌아간다. 실패하면 방에 머물며 원인을 안내한다. |

**차단 대상과 신고 내용 확인 (JECT-324)**

`userId`와 `bandId`는 모두 양의 정수여야 한다. 대표자 변경 알림을 받으면 새 상세 응답이 올 때까지 차단을 보류한다. 사용자가 차단을 확인하면 앱이 마지막으로 받은 방 정보에서 두 ID와 표시 이름을 다시 비교한다. 대상이 사라지거나 바뀌었으면 차단하지 않고 방에 남아 재확인을 안내한다.

`POST /block`은 대상 ID를 받지 않고 요청 처리 시점의 대표자를 차단한다. 앱이 변경을 알기 전에 서버에서 대표자가 바뀌는 경우까지 막으려면 서버가 확인한 대상 ID와 요청 시점의 대표자 ID를 대조해야 한다.

기타 신고는 입력칸의 글자 수와 제출 버튼, 저장소 모두 앞뒤 공백을 뺀 뒤 Dart `String.length`(UTF-16 코드 단위)로 센다. 1~100자만 제출할 수 있다. 한도를 넘으면 입력을 잘라내지 않고 기존 글자 수 표시를 강조한다. 다른 신고 사유에는 `detail`을 보내지 않는다.

**서버팀 확인 요청**

1. 신고·차단은 2026-12-10 서버 계약(`/reports`, `/block`)으로 반영했다. 차단 해제와 차단 목록 조회는 아직 없다.
2. 문의 생성 API 설명에는 아직 `CHAT_012`·`CHAT_013`이 없다. 앱은 문의 생성에서도 같은 코드를 차단 안내로 처리한다.
3. 방별 알림 설정은 2026-12-10 서버 계약(`PATCH /notification`, `muted`)으로 옮겼다. 끈 방에 새 메시지 푸시가 오지 않는지는 개발 서버 실계정으로 확인해야 한다.
4. Figma 나가기 확인창은 합류 전 문의 종료를 안내한다. 현재 `POST /leave`는 해당 사용자의 목록에서만 방을 숨긴다. 문의 종료를 적용하려면 서버가 종료 상태와 쓰기·수락 가능 여부를 반환하고 양쪽에 반영해야 한다.

[문의방 더보기](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2216-138226) · [공연방 메뉴](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2543-31165) · [나가기 확인창](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2216-138263)

실제 공고에 연결된 문의방은 공고 상세에서 공연 날짜·지역·장소를 읽어 공고 바로가기에 표시한다. 공고를 조회할 수 없어도 기존 대화와 발신 권한은 유지한다.
