import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_preview_concert.dart';
import 'package:highfive/features/ticketing/presentation/widgets/concert_ticket_create_form.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_concert_poster.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dropdown.dart';
import 'package:highfive/shared/widgets/app_text_field.dart';

Finder _key(String id) => find.byKey(ValueKey('ticketCreate_$id'));

Widget _app(
  FutureOr<void> Function(LiveTicketPageDraft) submit, {
  DateTime? start,
  bool submitting = false,
  VoidCallback? onCancel,
  Future<List<TicketPreviewBand>> Function()? loadPreviewBands,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: ConcertTicketCreateForm(
      venueMap: const SizedBox.expand(),
      submitting: submitting,
      onSubmit: submit,
      onCancel: onCancel,
      concertStart: start,
      concertTitle: '예시 공연명',
      concertPlace: '테스트 공연장',
      concert: const TicketPreviewConcert(
        posterImageUrl: 'https://example.invalid/poster.jpg',
        address: '가상 공연장 주소',
        genres: ['인디'],
      ),
      loadPreviewBands: loadPreviewBands,
    ),
  ),
);

Future<void> _tap(WidgetTester tester, String id) async {
  await tester.ensureVisible(_key(id));
  await tester.pumpAndSettle();
  await tester.tap(_key(id));
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String id, String value) async {
  await tester.ensureVisible(_key(id));
  await tester.enterText(_key(id), value);
  await tester.pump();
}

Future<void> _paymentFields(WidgetTester tester) async {
  await _enter(tester, 'salesLimit', '20');
  await _enter(tester, 'bankName', ' 테스트은행 ');
  await _enter(tester, 'accountNumber', '321-765');
  await _enter(tester, 'accountHolder', '가상 예금주');
}

Future<void> _pickDeadline(
  WidgetTester tester,
  DateTime day,
  TimeOfDay time,
) async {
  await _tap(tester, 'cancelDeadline');
  final date = day.toIso8601String().split('T').first;
  await tester.tap(find.byKey(ValueKey('concertDate_$date')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('concertDate_confirm')));
  await tester.pumpAndSettle();
  expect(find.byType(TimePickerDialog), findsNothing);
  await _tap(tester, 'cancelTime');
  expect(tester.testTextInput.isVisible, isFalse);
  final confirm = find.byKey(const ValueKey('appTime_confirm'));
  for (final (key, value) in [('hour', time.hour), ('minute', time.minute)]) {
    final picker = tester.widget<CupertinoPicker>(
      find.byKey(ValueKey('appTime_$key')),
    );
    picker.scrollController!.jumpToItem(value);
  }
  await tester.pumpAndSettle();
  await tester.tap(confirm);
  await tester.pumpAndSettle();
  expect(
    tester.widget<AppDropdown>(_key('cancelTime')).value,
    '${time.hour}:${time.minute}',
  );
}

void main() {
  testWidgets('작은 화면에서 키보드가 열려도 각 작성 단계의 입력 커서와 다음 버튼이 보인다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..viewPadding = const FakeViewPadding(top: 24, right: 84, bottom: 34)
      ..padding = const FakeViewPadding(top: 24, right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app((_) {}));

    Future<void> type(String id, String value) async {
      final field = _key(id);
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pump();
      tester.view
        ..viewInsets = const FakeViewPadding(bottom: 300)
        ..padding = const FakeViewPadding(top: 24, right: 84);
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget, reason: id);
      tester.testTextInput.enterText(value);
      await tester.pumpAndSettle();

      final editable = tester.state<EditableTextState>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      final render = editable.renderEditable;
      final caret = render.getLocalRectForCaret(
        editable.textEditingValue.selection.extent,
      );
      final next = tester.getRect(_key('next'));
      expect(editable.widget.focusNode.hasFocus, isTrue, reason: id);
      expect(
        render.localToGlobal(caret.topLeft).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(_key('previous')).dy),
        reason: id,
      );
      expect(
        render.localToGlobal(caret.bottomRight).dy,
        lessThanOrEqualTo(next.top),
        reason: id,
      );
      expect(next.right, lessThanOrEqualTo(404 - 84));
      expect(next.bottom, lessThanOrEqualTo(568 - 300));
      expect(_key('next').hitTestable(), findsOneWidget);
      tester.view
        ..resetViewInsets()
        ..padding = const FakeViewPadding(top: 24, right: 84, bottom: 34);
      await tester.pumpAndSettle();
    }

    await type('price', '15000');
    await type('bankName', '테스트은행');
    await type('accountNumber', '123456789');
    await type('accountHolder', '테스트');
    await type('salesLimit', '20');
    await _tap(tester, 'next');
    await type('intro', '합동 공연 소개');
    await type('notice', List.filled(15, '공연 안내 사항').join('\n'));
    await _tap(tester, 'next');
    await type('contactPhone', '01000000000');
    await type('contactLink', 'https://example.test/contact');
  });

  testWidgets('작은 화면에서 입력 단계의 진행 버튼은 스크롤과 무관하게 유지된다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app((_) {}));
    final cta = _key('next');
    final before = tester.getRect(cta);
    expect(cta.hitTestable(), findsOneWidget);
    final scroll = Scrollable.of(tester.element(_key('cancelTime'))).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(cta), before);
    await _paymentFields(tester);
    await _tap(tester, 'next');
    expect(_key('intro').hitTestable(), findsOneWidget);
    final height = tester.getSize(_key('intro')).height;
    await _enter(tester, 'intro', '첫 줄\n다음 줄');
    expect(tester.getSize(_key('intro')).height, greaterThan(height));
    expect(tester.getRect(cta), before);
    await _tap(tester, 'next');
    expect(tester.getRect(cta), before);
    await _tap(tester, 'previous');
    expect(_key('intro'), findsOneWidget);
  });
  testWidgets('상단 뒤로 가기는 이전 단계로 이동하고 첫 단계에서만 작성을 취소한다', (tester) async {
    var cancels = 0;
    await tester.pumpWidget(_app((_) {}, onCancel: () => cancels++));
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'previous');
    expect(cancels, isZero);
    expect(_key('salesLimit'), findsOneWidget);
    await _tap(tester, 'previous');
    expect(cancels, 1);
  });

  testWidgets('가격을 수정하면 천 단위가 다시 표시되고 지운 값은 무료로 제출한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    final price = tester.widget<AppTextField>(_key('price')).controller!;
    await _enter(tester, 'price', '1200000');
    expect(price.text, '1,200,000');
    await _enter(tester, 'price', '10,000');
    expect(price.text, '10,000');
    await _enter(tester, 'price', '');
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    await _tap(tester, 'submit');
    expect(calls.single.price, isNull);
  });
  testWidgets('현재 단계의 필수 입력을 채워야 다음 단계나 미리보기를 연다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _tap(tester, 'next');

    expect(_key('error_price'), findsNothing);
    for (final id in [
      'salesLimit',
      'bankName',
      'accountNumber',
      'accountHolder',
    ]) {
      expect(_key('error_$id'), findsOneWidget);
    }
    expect(_key('intro'), findsNothing);
    expect(_key('submit'), findsNothing);

    await _enter(tester, 'price', '15000');
    await _paymentFields(tester);
    await _tap(tester, 'next');
    expect(_key('intro'), findsOneWidget);
    expect(_key('contactPhone'), findsNothing);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    expect(_key('error_contactPhone'), findsOneWidget);
    expect(_key('error_policy'), findsOneWidget);
    expect(_key('submit'), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('문의 휴대폰은 숫자만 쳐도 자동으로 구분되고 미리보기와 저장까지 유지된다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'next');

    const phone = 'contactPhone';
    const displayed = '010-0000-0000';
    final controller = tester.widget<AppTextField>(_key(phone)).controller!;
    await _enter(tester, phone, '0100000000');
    expect(controller.text, '010-0000-000');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    expect(_key('error_contactPhone'), findsOneWidget);
    await _enter(tester, phone, '01000000000');
    expect(controller.text, displayed);
    await _tap(tester, 'next');
    expect(find.textContaining(displayed), findsWidgets);
    await _tap(tester, 'submit');
    expect(calls.single.contactPhone, displayed);
    expect(calls.single.accountNumber, '321-765');
  });

  testWidgets('이전 단계에서 수정한 내용이 유료 미리보기와 최종 요청에 반영된다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _enter(tester, 'price', '15000');
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _enter(tester, 'intro', ' 초여름 합동공연 ');
    await _enter(tester, 'notice', '입장 전 안내');
    await _tap(tester, 'next');
    await _enter(tester, 'contactPhone', '000-0000-0000');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    expect(calls, isEmpty);

    await _tap(tester, 'previous');
    expect(find.text('000-0000-0000'), findsOneWidget);
    await Navigator.of(tester.element(_key('contactPhone'))).maybePop();
    await tester.pumpAndSettle();
    expect(find.text(' 초여름 합동공연 '), findsOneWidget);
    expect(find.text('입장 전 안내'), findsOneWidget);
    await _enter(tester, 'notice', '입장 시 안내');
    await _tap(tester, 'previous');
    expect(
      tester.widget<AppTextField>(_key('price')).controller!.text,
      '15,000',
    );
    await _enter(tester, 'price', '12000');
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _tap(tester, 'next');

    expect(find.textContaining(RegExp(r'12,?000')), findsWidgets);
    expect(find.textContaining('초여름 합동공연'), findsWidgets);
    expect(find.textContaining('입장 시 안내'), findsWidgets);
    expect(find.textContaining('000-0000-0000'), findsWidgets);
    expect(find.text('예시 공연명'), findsOneWidget);
    expect(find.textContaining('가상 예금주'), findsNothing);
    expect(find.textContaining('321-765'), findsNothing);
    expect(find.textContaining('테스트은행'), findsNothing);
    expect(find.textContaining('판매 수량'), findsNothing);
    expect(find.textContaining('판매 한도'), findsNothing);
    expect(find.textContaining('남은 티켓'), findsNothing);
    expect(calls, isEmpty);
    await _tap(tester, 'submit');

    final draft = calls.single;
    expect(draft.price, 12000);
    expect(draft.salesLimit, 20);
    expect(draft.bankName, '테스트은행');
    expect(draft.accountNumber, '321-765');
    expect(draft.accountHolder, '가상 예금주');
    expect(draft.contactPhone, '000-0000-0000');
    expect(draft.contactLink, isNull);
    expect(draft.intro, '초여름 합동공연');
    expect(draft.notice, '입장 시 안내');
    expect(draft.cancelDeadline, isNull);
    expect(draft.policyConfirmed, isTrue);
  });

  testWidgets('공연장과 출연 팀을 전용 미리보기에서 보고 스크롤해도 확정 버튼이 유지된다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var lineupLoads = 0;
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(
      _app(
        calls.add,
        loadPreviewBands: () async {
          lineupLoads++;
          return const [
            TicketPreviewBand(
              name: '달빛 합주단',
              order: 1,
              memberCount: 3,
              genres: ['포크'],
              setlistPreview: ['여름밤 한 곡'],
              setlistTotalCount: 1,
            ),
          ];
        },
      ),
    );
    await tester.pumpAndSettle();
    final poster = tester.widget<Image>(
      find.descendant(
        of: find.byType(TicketConcertPoster),
        matching: find.byType(Image),
      ),
    );
    final provider = poster.image as ResizeImage;
    expect(
      (provider.imageProvider as NetworkImage).url,
      'https://example.invalid/poster.jpg',
    );
    expect(provider.width, 172);
    expect(provider.height, 172);
    expect(provider.policy, ResizeImagePolicy.fit);
    expect(find.textContaining('인디'), findsOneWidget);
    expect(find.textContaining('달빛 합주단'), findsOneWidget);
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _enter(tester, 'intro', '여름밤 공연 소개');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid/contact');
    await _tap(tester, 'policy');
    expect(lineupLoads, 1);
    await _tap(tester, 'next');
    expect(lineupLoads, 1);
    expect(_key('intro'), findsNothing);
    expect(find.text('예시 공연명'), findsOneWidget);
    expect(find.textContaining('달빛 합주단'), findsWidgets);
    expect(find.textContaining('가상 공연장 주소'), findsWidgets);

    final cta = _key('submit');
    expect(cta.hitTestable(), findsOneWidget);
    final before = tester.getRect(cta);
    final scroll = Scrollable.of(tester.element(find.text('예시 공연명'))).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(cta), before);
    expect(cta.hitTestable(), findsOneWidget);
    expect(calls, isEmpty);
    await _tap(tester, 'previous');
    expect(_key('contactLink'), findsOneWidget);
    await _tap(tester, 'next');
    await _tap(tester, 'submit');
    expect(calls.single.price, isNull);
    expect(calls.single.accountNumber, '321-765');
  });

  testWidgets('출연 조회 실패 후 미리보기의 재조회 결과를 첫 단계에서도 유지한다', (tester) async {
    var loads = 0;
    const band = TicketPreviewBand(name: '소리 팀', setlistTotalCount: 0);
    await tester.pumpWidget(
      _app(
        (_) {},
        loadPreviewBands: () async {
          if (++loads == 1) throw StateError('조회 실패');
          return [band];
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(_key('retryBands'), findsOneWidget);
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    expect(loads, 1);
    final retry = find.byKey(const ValueKey('ticketPreview_retryBands'));
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.textContaining(band.name), findsWidgets);
    await _tap(tester, 'previous');
    await _tap(tester, 'previous');
    await _tap(tester, 'previous');
    expect(find.textContaining(band.name), findsOneWidget);
    expect(_key('retryBands'), findsNothing);
    expect(loads, 2);
  });

  testWidgets('무료 미리보기는 입금 계좌를 숨기고, 최종 요청은 가격 없이 전송한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _enter(tester, 'price', '15000');
    await _tap(tester, 'free');
    final amount = tester.widget<AppTextField>(_key('price'));
    expect(amount.enabled, isFalse);
    expect(amount.controller!.text, isEmpty);
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid/contact');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');

    expect(calls, isEmpty);
    expect(find.textContaining('무료'), findsWidgets);
    expect(find.textContaining('321-765'), findsNothing);
    expect(find.textContaining('가상 예금주'), findsNothing);
    expect(
      find.textContaining('https://example.invalid/contact'),
      findsWidgets,
    );
    await _tap(tester, 'submit');

    expect(calls.single.price, isNull);
    expect(calls.single.accountNumber, '321-765');
    expect(calls.single.contactPhone, isNull);
    expect(calls.single.contactLink, 'https://example.invalid/contact');
    expect(calls.single.intro, isNull);
    expect(calls.single.notice, isNull);
  });

  testWidgets('가격·판매 수량·계좌번호와 문의 채널의 형식을 각각 검사한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _paymentFields(tester);
    await _enter(tester, 'price', '0');
    await _enter(tester, 'salesLimit', '2147483648');
    await _enter(tester, 'accountNumber', 'abc123');
    await _tap(tester, 'next');
    for (final id in ['price', 'salesLimit', 'accountNumber']) {
      expect(_key('error_$id'), findsOneWidget);
    }

    await _enter(tester, 'price', '1000');
    await _enter(tester, 'salesLimit', '1');
    await _enter(tester, 'accountNumber', '321-765');
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactPhone', '1234');
    await _enter(tester, 'contactLink', 'file:///tmp/contact');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    expect(_key('error_contactPhone'), findsOneWidget);
    expect(_key('error_contactLink'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('한국 시각으로 고른 마감은 공연 시작 시각까지 허용한다', (tester) async {
    final day = DateTime.now().toUtc().add(const Duration(days: 2));
    final start = DateTime.utc(day.year, day.month, day.day, 12, 30);
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add, start: start));
    await _tap(tester, 'free');
    await _paymentFields(tester);

    await _pickDeadline(tester, day, const TimeOfDay(hour: 21, minute: 31));
    await _tap(tester, 'next');
    expect(_key('error_cancelDeadline'), findsOneWidget);
    expect(calls, isEmpty);

    await _pickDeadline(tester, day, const TimeOfDay(hour: 21, minute: 30));
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    await _tap(tester, 'submit');
    expect(calls.single.cancelDeadline, start);
    expect(calls.single.cancelDeadline!.isUtc, isTrue);
  });

  testWidgets('마감을 초기화하면 공연 시작 시각으로 돌아가고 서버 기본값을 사용한다', (tester) async {
    final day = DateTime.now().toUtc().add(const Duration(days: 2));
    final start = DateTime.utc(day.year, day.month, day.day, 12, 30);
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add, start: start));
    await _paymentFields(tester);
    await _pickDeadline(tester, day, const TimeOfDay(hour: 18, minute: 45));
    await _tap(tester, 'resetDeadline');
    expect(tester.widget<AppDropdown>(_key('cancelTime')).value, '21:30');
    expect(_key('resetDeadline'), findsNothing);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    await _tap(tester, 'submit');
    expect(calls.single.cancelDeadline, isNull);
  });

  testWidgets('입력 폼이 계정 변경으로 사라지면 기존 미리보기와 제출도 닫힌다', (tester) async {
    final owner = ValueNotifier(true);
    addTearDown(owner.dispose);
    final calls = <LiveTicketPageDraft>[];
    const signedOut = ValueKey('signedOut');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appDefault,
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: owner,
            builder: (_, active, _) => active
                ? SingleChildScrollView(
                    child: ConcertTicketCreateForm(
                      venueMap: const SizedBox.expand(),
                      submitting: false,
                      onSubmit: calls.add,
                    ),
                  )
                : const SizedBox(key: signedOut),
          ),
        ),
      ),
    );
    await _tap(tester, 'free');
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');
    expect(_key('submit').hitTestable(), findsOneWidget);

    owner.value = false;
    await tester.pumpAndSettle();

    expect(find.byKey(signedOut), findsOneWidget);
    expect(_key('submit'), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('저장 중 같은 제출 콜백을 다시 눌러도 한 번만 요청하고 뒤로 갈 수 없다', (tester) async {
    final response = Completer<void>();
    final calls = <LiveTicketPageDraft>[];
    Future<void> submit(LiveTicketPageDraft draft) {
      calls.add(draft);
      return response.future;
    }

    await tester.pumpWidget(_app(submit, submitting: true));
    expect(tester.widget<AppTextField>(_key('bankName')).enabled, isFalse);
    expect(tester.widget<AppButton>(_key('next')).onPressed, isNull);
    await tester.pumpWidget(_app(submit));
    await _tap(tester, 'free');
    await _paymentFields(tester);
    await _tap(tester, 'next');
    await _tap(tester, 'next');
    await _enter(tester, 'contactLink', 'https://example.invalid');
    await _tap(tester, 'policy');
    await _tap(tester, 'next');

    final confirm = tester.widget<AppButton>(_key('submit')).onPressed!;
    confirm();
    confirm();
    await tester.pump();

    expect(calls, hasLength(1));
    await tester.tap(_key('previous'));
    await tester.pump();
    expect(_key('submit'), findsOneWidget);
    expect(tester.widget<AppButton>(_key('submit')).onPressed, isNull);
    expect(tester.widget<AppButton>(_key('submit')).loading, isTrue);

    await Navigator.of(tester.element(_key('submit'))).maybePop();
    await tester.pump();
    expect(_key('submit'), findsOneWidget);
    expect(_key('contactPhone'), findsNothing);
    response.complete();
    await tester.pumpAndSettle();
    expect(_key('submit'), findsNothing);
    expect(_key('contactLink'), findsOneWidget);
    expect(calls, hasLength(1));
  });
}
