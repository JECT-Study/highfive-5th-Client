# JECT-155 문의 채팅 fake 계약

실서버 API와 앱 연결은 [chat.md](./chat.md)를 본다. 기본 연결은 실서버다.
이 문서는 명시적으로 선택한 dev fake 세션(`FakeChatStore`)과 화면 동작을 설명한다.
fake는 테스트와, 서버에 아직 없는 기능(공연 채팅방·대표자 변경 안내)의 데모에 쓴다. 방별 안 읽은 수와 읽음 위치는 실서버 계약에도 있다.

## 연결과 수명

- `app/env.dart`: `--flavor dev --dart-define=CHAT_FAKE=true`일 때만 fake를 쓴다.
  기본 dev와 prod는 실서버 저장소를 쓴다. 기존 인증 redirect를 그대로 따른다.
- `app/chat_composition.dart`: 인증 완료 세션마다 `FakeChatStore`를 만든다.
  로그인 세션 변경/로그아웃/복원 오류에서 이전 store와 모든 actor 핸들을 폐기한다.
  토큰을 actor/밴드/대표자 권한으로 해석하지 않는다.
- 로그아웃 버튼의 app router 콜백이 네트워크 완료를 기다리기 전에 채팅 gate를
  닫는다. auth 구현은 수정하지 않는다. 약관 완료 후 profile/bandStart/home은
  기존 router가 허용하는 동일한 인증 진입 범위로 취급한다.
- 앱 조합 계층은 기존 `SessionExpiry` 알림도 구독해 같은 gate를 닫는다.
  인증 저장소 정리가 완료되기를 기다리지 않고 채팅 수명을 끝낸다.
  router 생성부터 gate 구독을 유지하므로 첫 채팅 진입 전 만료도 기록한다.
- 메시지 탭의 `FAKE` 표시와 actor 선택으로 참여희망팀 대표와 주최팀 대표를
  바꿔 같은 방에서 양방향 메시지를 주고받는다. 서버에 저장하지 않는다.
- 실서버 공고 문의방의 **공고 보기**는 방 상세가 준 양의 `recruitPostId`로 공고 상세를 연다.
  공고를 닫으면 같은 방으로 돌아온다. dev fake의 공고 띠에는 이동 버튼이 없다.

## 공개 seam과 가정

`features/chat/models/chat_room.dart`, `data/repositories/chat_repository.dart`:

| 항목 | 계약 |
| --- | --- |
| `roleRevision` | 핸들의 권한 임기. 폐기된 핸들은 `sessionEnded`를 던진다 |
| `createInquiry(recruitPostId, bandId)` | `Future<String>` 방 id. fake는 store에 등록한 공고(`posts`)만 받는다 |
| `inbox(tab: ...)` | 전체·받은·보낸 문의 및 데모 공연 채팅을 탭별로 조회 |
| `leaveRoom(roomId)` | 현재 사용자 메시지함에서 방을 숨김. 신규 메시지나 재문의로 다시 표시 |
| `watchRoom(roomId)` | `Stream<ChatRoom>`, 메시지와 접근 권한(`access`)·보는 쪽(`viewer`) snapshot |
| `loadOlder(roomId)` | 더 오래된 메시지. fake는 한 번에 다 주므로 할 일이 없다 |
| `send(roomId, text)` | `Future<void>`, 공백 제거, 빈 메시지/팀원/외부 팀/폐기 핸들 거부 |
| `dispose()` | 구독 종료, 보관된 핸들의 읽기·쓰기 재사용 거부 |

`actor`, `openInquiry(InquiryTarget)`, `rooms()`는 서버 계약에 없는 fake 전용 멤버로
`FakeChatRepository`에만 있다. fake의 필드는 로컬 가정이다. `fake-room-N`은 로그인 수명 안의
식별자이며 서버 방 ID가 아니다. 메시지 ID·작성자 ID·팀 ID·시각은 변경하지 않고
snapshot은 읽기 전용이다. 중복 방 방지는 fake 프로세스 안에서만 보장한다.
실제 멱등성·권한·메시지 전달 보장은 서버 계약과 서버 검증이 필요하다.

고정 fixture: `fake-applicant-leader`/`fake-applicant` (소음공장 대표),
`fake-host-leader`/`fake-host` (오프비트 대표),
`fake-applicant-member`/`fake-applicant` (소음공장 팀원).
공고 ID는 `fake-post`. 어느 것도 실제 로그인 계정/역할을 뜻하지 않는다.

## 후속 작업 경계

- 156: `ChatRoomAccess.canDecide`는 주최팀 대표만 true.
  `ChatRoomView.decisionBuilder` 슬롯에 수락/거절 UI를 연결한다.
  참가 수락·권한 반영·초대 메시지 전송은 이 PR에 없다.
- 157: `rooms()` snapshot과 방 이동 콜백을 사용해 목록/미확인 필터를 확장한다.
- 158: `ChatRoomKind`와 `ChatRoomAccess`로 공연 채팅/읽기 전용을 확장한다.
  이 PR이 생성하는 방은 inquiry뿐이다.
- 176: 저장된 메시지는 작성자 ID를 보존한다. 이후 서버가 반환하는 현재 권한을
  snapshot에 반영하는 구현으로 확장한다. 대표자 이관 명령은 이 PR에 없다.

## 화면과 상태

Figma 실제 프레임 `1539:8705`와 주최팀 `1332:3637`을 읽었다.
`1502:12624`는 주최팀 화면의 오버레이 상태이므로 기본 화면 비교에 쓰지 않는다.
주요 동작은 메시지 보내기이며, 상대 팀 → 공고 → 대화 → 입력 순서다.
상단/공고 띠/말풍선/시스템 문구/입력은 기존 v3 공통 위젯을 사용한다.
주최자 수락 카드, 더보기 동작, 응답시간 통계는 후속 작업/서버 계약이 없어 비활성이다.

Layout: 고정 상단 바와 공고 띠, 역방향 메시지 `ListView` 하나, SafeArea 입력창.
목록은 높이가 제한된 `Align(topCenter)` 안에서 `shrinkWrap`하므로 짧은 이력은
공고 아래에서 시작한다. 긴 이력은 기존 역방향 스크롤의 최신 위치(0)를 유지하고,
과거를 읽다가 전송해도 최신 메시지로 돌아온다.
시각은 로컬 시간으로 변환한 뒤 앱 locale과 독립적인 `오전/오후h:mm`을 표시한다.
자정/정오는 각각 `오전12:00`/`오후12:00`이다.
연결 없는 공고는 정보만 표시하고 더보기는 숨긴다.
관련 공통 위젯의 `showAction`/`showMore`는 기본 true를 유지하며,
이 화면에서만 실제 콜백 유무에 따라 표시한다. 임시 경로나 메뉴를 만들지 않는다.
방은 root navigator에 열어 하단 탭과 입력창이 겹치지 않는다.
키보드가 열리면 보조 공고 띠/역할 선택기를 접어 작은 화면의 입력 공간을 확보한다.
FAKE 표시는 상단 바에도 남는다. 팀원 보기에서는 작성자 이름을 표시한다.
대표자 보기에서도 각 말풍선의 접근성 label에 작성자와 송수신 방향을 제공한다.

| 상태 | 표시와 다음 동작 |
| --- | --- |
| 미연결/로그인 없음 | 채팅 준비 안내. 운영 데이터처럼 빈 목록을 표시하지 않음 |
| 첫 구독 대기 | 로딩. 빈 대화나 입력창을 표시하지 않음 |
| 빈 목록/대화 | 문의 없음/문의 시작 시스템 문구. fake 신청팀 대표는 문의 시작 가능 |
| 구독 실패/없는 방 | 오류와 재시도/뒤로가기 |
| 전송 중 | 중복 명령과 입력 차단 |
| 전송 성공 | 스트림 갱신과 입력 초기화 |
| 전송 실패 | 입력 유지, 원인 안내, 다시 보내기 |
| 팀원 | 읽기 전용 입력창 |
| 세션/actor 교체 | 이전 핸들 폐기, 입력과 늦은 명령 결과 제거 |

명령은 완료 시 backing actor 핸들을 다시 확인한다. 일시정지된 구독의 대기열에는
데이터 대신 갱신 신호만 넣고 전달 시 snapshot을 읽어 폐기된 세션의 데이터를 버린다.
연결 불가/접근 불가 오류는 자동 재시도하지 않고 즉시 안내한다.

## 확인 순서와 남은 한계

실패 시 `chatFakeStoreProvider`의 환경/세션 조건 → `appChatRepositoryProvider`의
actor → repository 접근 권한 → `chatRoomProvider` 구독 → command 상태 순으로 확인한다.

직접 확인: 인증된 dev fake에서 메시지 탭 → 문의 시작 → 메시지 보내기 →
주최 대표로 전환 → 받은 메시지 확인/응답 → 팀원으로 전환해 입력 차단 확인 →
로그아웃/다른 계정으로 로그인 후 이전 방이 사라졌는지 확인한다.
사용자의 이해 완료나 실기기 검증은 에이전트가 대신 선언하지 않는다.

실서버 전송/영속 저장/오프라인 재전송/다중 기기/접근성 수동 검증은 미확인이다.
시뮬레이터와 브라우저를 실행하지 않는다. PR에는 동일 HEAD의 headless 실제 위젯
캡처와 비교 보고서 경로를 기록한다. 픽셀 일치나 WCAG 전체 통과를 주장하지 않는다.
