# 토큰 단계 밖 값 목록

토큰 단계에 없는 값을 연산, 상수, 리터럴로 만들어 쓰는 곳의 목록이다. 값은 Figma 시안에서 왔으므로 코드는 바꾸지 않았다. 값을 정하는 절차는 [design-tokens 2절](./design-tokens.md#2-바꾸는-절차)을 따른다.

기준 커밋은 `6c9f746c`이다. 생성 파일과 테마 파일은 조사에서 뺐다. 줄 번호는 이 커밋 기준이라 이후 변경으로 어긋날 수 있다.

팀이 정할 것은 다섯 가지다. 48, 56처럼 반복되는 간격을 범용 단계로 올릴지 정한다. 아이콘 크기 14, 16, 18, 20을 단계로 둘지 정한다. 모서리 4를 단계로 둘지 정한다. 화면 코드에서 컴포넌트 토큰을 쓰지 않는다는 규칙과 실제 사용이 어긋나는 곳은 어느 쪽에 맞출지 정한다. 웹 값 3, 5, 22, 40, 14를 어떻게 처리할지 정한다.

## 1. 토큰 연산으로 만든 값 (앱), 계산 가능 41건, 지역 상수 포함 7건

| 결과 값 | 단계에 있나 | 곳 수 | 식 (대표) | 위치 |
| --- | --- | --- | --- | --- |
| 48 | 없음 | 6 | `x8 + x4` | profile_info_view.dart:191, profile_info_view.dart:192, profile_photo_view.dart:126, band_details_view.dart:106, band_photo_view.dart:96, band_start_view.dart:149 |
| 22 | 없음 | 4 | `x5 + x0_5 / x3_5 + x2` | band_basics_view.dart:76, concert_chat_participants.dart:87, concert_chat_participants.dart:220, concert_info_tab.dart:306 |
| 56 | 없음 | 4 | `x8 + x6` | profile_info_view.dart:212, band_details_view.dart:124, band_start_view.dart:161, ticket_audience_preview.dart:377 |
| 44 | 없음 | 3 | `x8 + x3 / x6 + x5` | band_basics_view.dart:94, ticket_account_owner_view.dart:339, ticket_account_owner_view.dart:340 |
| 64 | 없음 | 3 | `x8 + x8 / x8 * 2` | ticket_editor_view.dart:172, ticket_audience_preview.dart:377, chat_top_bar.dart:48 |
| 15 | 없음 | 2 | `x7_5 / 2 / x5 - x2_5 / 2` | concert_chat_participants.dart:102, home_show_card.dart:51 |
| 60 | 없음 | 2 | `x7_5 * 2` | live_entry_guest_search.dart:153, live_entry_guest_search.dart:220 |
| 5 | 없음 | 1 | `x2_5 / 2` | live_home_carousel.dart:99 |
| 11 | 없음 | 1 | `AppTagTokens.squarePaddingY + x1_5` | home_show_card.dart:144 |
| 28 | 없음 | 1 | `x5 + x2` | live_home_band_section.dart:92 |
| 34 | 없음 | 1 | `x8 + x0_5` | band_basics_view.dart:150 |
| 36 | 없음 | 1 | `x8 + x1` | band_basics_view.dart:230 |
| 38 | 없음 | 1 | `x8 + x1_5` | live_booking_management.dart:173 |
| 42 | 없음 | 1 | `x8 + x2_5` | concert_ticket_tab.dart:357 |
| 46 | 없음 | 1 | `AppButtonTokens.mediumHeight + x1` | home_show_card.dart:282 |
| 50 | 없음 | 1 | `x8 + x4_5` | live_entry_scan_surface.dart:88 |
| 52 | 없음 | 1 | `40.0 + x3` | concert_info_tab.dart:64 |
| 58 | 없음 | 1 | `x8 + x6 + x0_5` | band_basics_view.dart:115 |
| 67 | 없음 | 1 | `AppInputTokens.height + x5` | chat_room_view.dart:466 |
| 68 | 없음 | 1 | `AppButtonTokens.largeHeight + 2 * x2` | keyboard_layout.dart:18 |
| 76 | 없음 | 1 | `x2_5 + AppButtonTokens.largeHeight + x3_5` | live_booking_rows.dart:345 |
| 80 | 없음 | 1 | `x5 * 4` | live_booking_management.dart:365 |
| 87 | 없음 | 1 | `AppInputTokens.height + 2 * x5` | keyboard_layout.dart:17 |
| 90 | 없음 | 1 | `x2_5 + x5 * 4` | live_booking_management.dart:364 |

지역 상수·동적 값이 섞여 숫자로 계산하지 않은 식:
- features/chat/presentation/widgets/concert_chat_participants.dart:53 `safeWidth - AppSpacing.x8 - AppSpacing.x6`
- features/feeds/presentation/widgets/feed_post_form.dart:353 `_size + AppSpacing.x1_5`
- features/ticketing/presentation/widgets/ticket_sales_card.dart:185 `constraints.maxWidth - AppSpacing.x2`
- features/ticketing/presentation/widgets/ticket_sales_card.dart:186 `labelWidth + AppSpacing.x2 * 2`
- shared/widgets/home/home_team_profile.dart:44 `AppSpacing.x3_5 * 2 + _avatarSize + AppSpacing.x2_5 + _codeBoxHeight`
- shared/widgets/message/message_bubble.dart:101 `_concertTextMaxWidth + AppSpacing.x4_5 * 2`
- shared/widgets/message/message_swipe_row.dart:36 `_actionWidth + AppSpacing.x2_5`

## 2. 단계 밖 private 상수 (앱)

### 간격
| 값 | 이름 | 위치 |
| --- | --- | --- |
| 28 | `logoGap` | features/auth/presentation/views/login_view.dart:264 |
| 29 | `helpGap` | features/auth/presentation/views/login_view.dart:267 |
| 3 | `gap` | features/feeds/presentation/widgets/feed_post_form.dart:485 |
| 96 | `_bottomInset` | features/feeds/presentation/widgets/feed_tab.dart:56 |
| 96 | `_bottomInset` | features/schedules/presentation/widgets/schedule_tab.dart:31 |
| 28 | `_trailingGap` | shared/widgets/list/notification_row.dart:185 |
| 3 | `_concertSubtitleGap` | shared/widgets/message/chat_top_bar.dart:50 |
| 3 | `_dashGap` | shared/widgets/show/show_lineup_item.dart:251 |
| 3 | `_gap` | shared/widgets/show/show_team_avatar.dart:126 |

### 모서리
| 값 | 이름 | 위치 |
| --- | --- | --- |
| 4 | `_radius` | features/lineup/presentation/views/lineup_view.dart:503 |
| 4 | `_posterRadius` | shared/widgets/list/show_list_item.dart:62 |
| 4 | `_radius` | shared/widgets/message/report_item.dart:102 |
| 2 | `_reactionImageRadius` | shared/widgets/show/show_feed_post.dart:65 |

### 글자 (행간·자간)
| 값 | 이름 | 위치 |
| --- | --- | --- |
| 26 | `titleSize` | features/auth/presentation/views/login_view.dart:262 |
| 1.5 | `subtitleLineHeight` | features/auth/presentation/views/login_view.dart:263 |
| 1.4 | `headlineHeight` | features/home/presentation/views/home_view.dart:205 |
| 18 | `_messageLineHeight` | shared/widgets/message/inquiry_list_item.dart:37 |
| 6.8 | `_codeLetterSpacing` | shared/widgets/onboarding/onboarding_popup.dart:55 |

## 3. 아이콘 크기 리터럴 (앱, 기본 24 외)

| 크기 | 곳 수 | 위치 |
| --- | --- | --- |
| 14 | 1 | feed_tab.dart:396 |
| 16 | 4 | feed_post_detail_view.dart:489, feed_post_card.dart:198, feed_post_form.dart:532, feed_tab.dart:333 |
| 18 | 1 | feed_post_card.dart:256 |
| 20 | 6 | feed_post_form.dart:377, feed_post_form.dart:453, feed_post_form.dart:589, feed_post_manage_sheet.dart:226, feed_tab.dart:291, recruit_search_view.dart:105 |
| 60 | 2 | recruit_post_created_sheet.dart:42, ticket_application_link.dart:370 |

## 4. 화면 코드의 컴포넌트 토큰 직접 사용 (앱, 33곳), 문서 5절과 실제 사용이 어긋남, 팀 결정 필요

| 토큰 | 곳 수 | 위치 |
| --- | --- | --- |
| `AppSelectionTokens.touchSize` | 4 | live_account_owner_row.dart:51, live_account_owner_row.dart:87, live_account_owner_row.dart:171, live_booking_payment_row.dart:89 |
| `AppBottomSheetTokens.gap` | 3 | terms_agreement_sheet.dart:66, band_member_menu_sheet.dart:39, manual_song_form.dart:31 |
| `AppListRowTokens.height` | 3 | schedule_time_sheet.dart:42, schedule_time_sheet.dart:59, schedule_time_sheet.dart:98 |
| `AppListRowTokens.gap` | 2 | terms_agreement_sheet.dart:212, band_member_menu_sheet.dart:47 |
| `AppFormSectionTokens.gap` | 2 | band_edit_sections.dart:188, band_edit_sections.dart:277 |
| `AppInputTokens.height` | 2 | chat_room_view.dart:466, concert_chat_footer.dart:17 |
| `AppInputTokens.concertComposerBottomPadding` | 2 | concert_chat_footer.dart:18, concert_chat_footer.dart:112 |
| `AppTopBarTokens.height` | 2 | recruit_search_view.dart:135, recruit_search_view.dart:144 |
| `AppListRowTokens.iconSize` | 1 | terms_agreement_sheet.dart:216 |
| `AppDialogTokens.alertIconRadius` | 1 | chat_leave_confirmation.dart:54 |
| `AppNoticeTokens.paddingY` | 1 | concert_chat_footer.dart:20 |
| `AppTopBarTokens.iconButtonSize` | 1 | home_view.dart:183 |
| `AppTopBarTokens.iconSize` | 1 | home_view.dart:186 |
| `AppBottomSheetTokens.paddingTop` | 1 | manual_song_form.dart:29 |
| `AppBottomSheetTokens.handleHeight` | 1 | manual_song_form.dart:30 |
| `AppBottomSheetTokens.paddingBottom` | 1 | manual_song_form.dart:32 |
| `AppTopBarTokens.paddingX` | 1 | recruit_search_view.dart:147 |
| `AppNoticeTokens.radius` | 1 | recruit_favorite_list_body.dart:113 |
| `AppFilterTokens.paddingX` | 1 | recruit_post_filter_bar.dart:102 |
| `AppButtonTokens.smallPaddingX` | 1 | live_booking_management.dart:246 |
| `AppButtonTokens.largeHeight` | 1 | live_booking_rows.dart:345 |

## 5. 웹 단계 밖 값

| 속성 | 값 | 위치 |
| --- | --- | --- |
| border | `1.5px solid transparent` | features/tickets/components/PasswordStep.module.css:54 |
| border | `2px solid transparent` | features/tickets/components/PinField.module.css:19 |
| border | `2px solid var(--color-static-black)` | features/tickets/components/QrTicketCard.module.css:76 |
| outline | `2px solid var(--color-label-normal)` | shared/ui/SelectionControl.module.css:74 |
| border-radius | `14px` | features/tickets/components/QrTicketCard.module.css:8 |
| gap | `3px` | features/tickets/components/MyTicketView.module.css:33 |
| padding | `22px var(--space-5)` | features/tickets/components/MyTicketView.module.css:98 |
| padding-block | `40px` | features/tickets/components/MyTicketView.module.css:105 |
| padding | `5px 0` | features/tickets/components/MyTicketView.module.css:194 |
| height | `var(--input-height)` (컴포넌트 토큰을 기능 CSS에서 사용) | features/tickets/components/PasswordResetFlow.module.css:53 |

## 6. 이후 변경 반영 (공연 UI 후속 작업)

1~5절은 기준 커밋 `6c9f746c` 시점의 기록이다. 아래는 그 뒤 코드 변화이며, 줄 번호 대신 파일과 심볼로 가리킨다. 정적 패턴 검색 결과라 전수 보증은 아니다. 색·모서리·글자 크기·간격 리터럴은 가드(`tool/check_tokens.dart`, `tools/check-tokens.mjs`)가 막으며, 이 범위에서 새 위반은 없었다.

### 6.1 사라진 항목

- 3절 아이콘 60 `recruit_post_created_sheet.dart`: 파일이 삭제됐다. 성공 안내는 `recruit_post_create_view.dart`의 `_SuccessNotice`가 대신한다.
- 4절 `band_edit_sections.dart`의 `AppFormSectionTokens.gap`: 모두 `AppSpacing.x2`로 바뀌었다. `features`·`app`의 `App*Tokens.` 사용을 다시 세면 기준 33곳에서 31곳이다.
- 기준 표에 없었지만 이미 정리된 것: `entry_status_display.dart`의 `colorScheme` 직접 색, `feed_post_card.dart`의 `SizedBox(height: 44)`.

### 6.2 기준 표 정정

- 3절 `feed_post_write_view.dart`의 `dimension: 18`은 아이콘이 아니라 `CircularProgressIndicator`를 담는 스피너 칸이다. `widget_gallery_view.dart`의 `size: 20`은 개발 갤러리 예제다. 둘 다 3절 표에 없었다.
- 1절 64의 `chat_top_bar.dart` 식은 `_concertHeight = AppTopBarTokens.iconButtonSize + AppSpacing.x2_5 * 2`다. 컴포넌트 토큰이 섞인 연산이고 값은 64다.

### 6.3 새 예외

| 종류 | 결과 |
| --- | --- |
| 간격 | 새 단계 밖 간격 없음. `home_show_card.dart` `_BandSlot` 줄 계산 `(width + AppSpacing.x2_5) ~/ (_BandSlot._width + AppSpacing.x2_5)`는 칸 수를 세는 식이며 1절 지역 상수 혼합 목록과 같은 종류다. |
| 모서리 | 새 항목 없음 |
| 글자 | 새 항목 없음. `app_skeleton.dart`의 `_autoLineHeight`(1.2)는 행간이 auto인 스타일을 근사하는 뼈대 비율이다. |
| 색 | 새 직접 색 없음. `concert_setlist_preview.dart`의 `_EndMarkPainter`는 `colors.staticWhite`를 받고, `app_skeleton.dart`의 `_minAlpha`·`_maxAlpha`는 토큰 색에 곱하는 비율이다. |
| 아이콘·크기 | 아래 표 |

아이콘·크기 (단계 밖 고정값):

| 위치 | 값 | 설명 |
| --- | --- | --- |
| `recruit_post_create_view.dart` `_SuccessNotice`의 `_iconSlotSize`, `_checkIconSize` | 24, 20 | Figma로 확인한 private 칸·아이콘 크기. 아이콘 크기 토큰이 아니며 20은 3절 20과 같은 값이다. |
| `ticket_application_link.dart` `_addressHeight` | 47 | 주소 줄 최소 높이. 단계 없음. |
| `schedule_detail_view.dart` `_placeLabelWidth` | 40 | Figma 날짜·시간 정보행과 같은 라벨 폭. `loading_view.dart` `_labelWidth`와 기준에 있던 `concert_info_tab.dart` `_valueInset`(`40.0 + AppSpacing.x3`)에도 40이 있다. |
| `lineup_feedback.dart` `_minHeight` | 40 | 최소 높이 |
| `concert_participants_preview.dart` `_touchSize` | 44 | 탭 영역 최소 크기(체크리스트 A8) |
| `loading_view.dart` 스켈레톤 `_avatarSize`, `_posterWidth`, `_posterHeight`, `_profileSize`, `_bannerHeight`, `_cardHeight` | 44, 109, 86, 32, 180, 120 | 다른 위젯 치수를 복사한 뼈대 크기. 원본이 바뀌면 어긋난다. |

의도된 그래픽·레이아웃 치수(후보 아님): `schedule_detail_view.dart` `_mapHeight`(130), `ticket_concert_poster.dart` `_compactHeight`(86), `ticket_application_link.dart` `_dotSize`(2), `concert_setlist_preview.dart` `_EndMarkPainter`의 `_strokeWidth`(2.5, 시안에서 잰 X 굵기), `live_home_carousel.dart` `_baseCardHeight`(304, 기본 글자 크기에서 잰 가장 높은 카드), `lineup_slot_settings.dart` `_avatarSize`(40, `CircleAvatar` 기본 지름).

### 6.4 웹

`TicketPageSkeleton.module.css`의 `width`·`height`(px, em)는 가드 속성 밖이며 새 간격·모서리·글자·색 예외는 없다. 5절 10행은 그대로 남아 있다.
