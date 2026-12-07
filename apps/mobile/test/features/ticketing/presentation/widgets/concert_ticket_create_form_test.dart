import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/presentation/widgets/concert_ticket_create_form.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_text_field.dart';

Finder _key(String id) => find.byKey(ValueKey('ticketCreate_$id'));

Widget _app(
  ValueChanged<LiveTicketPageDraft> submit, {
  DateTime? start,
  bool submitting = false,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: SingleChildScrollView(
      child: ConcertTicketCreateForm(
        submitting: submitting,
        onSubmit: submit,
        concertStart: start,
      ),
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

Future<void> _requiredFields(WidgetTester tester) async {
  await _enter(tester, 'salesLimit', '20');
  await _enter(tester, 'bankName', ' 테스트은행 ');
  await _enter(tester, 'accountNumber', '000-000');
  await _enter(tester, 'accountHolder', '가상 예금주');
  await _tap(tester, 'policy');
}

Future<void> _pickDeadline(
  WidgetTester tester,
  DateTime day,
  TimeOfDay time,
) async {
  await _tap(tester, 'cancelDeadline');
  Navigator.of(tester.element(find.byType(DatePickerDialog))).pop(day);
  await tester.pumpAndSettle();
  Navigator.of(tester.element(find.byType(TimePickerDialog))).pop(time);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('입금·문의·금액·규정 누락은 제출 전에 해당 입력에 표시한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _tap(tester, 'submit');

    for (final id in [
      'price',
      'salesLimit',
      'bankName',
      'accountNumber',
      'accountHolder',
      'contactPhone',
      'policy',
    ]) {
      expect(_key('error_$id'), findsOneWidget);
    }
    expect(calls, isEmpty);
  });

  testWidgets('유료 설정은 직접 입력한 계좌와 전화번호 및 선택 안내를 전달한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _enter(tester, 'price', '15000');
    await _requiredFields(tester);
    await _enter(tester, 'contactPhone', '000-0000-0000');
    await _enter(tester, 'intro', ' 소개 ');
    await _enter(tester, 'notice', '안내');
    await _tap(tester, 'submit');

    final draft = calls.single;
    expect(draft.price, 15000);
    expect(draft.salesLimit, 20);
    expect(draft.bankName, '테스트은행');
    expect(draft.accountNumber, '000-000');
    expect(draft.accountHolder, '가상 예금주');
    expect(draft.contactPhone, '000-0000-0000');
    expect(draft.contactLink, isNull);
    expect(draft.intro, '소개');
    expect(draft.notice, '안내');
    expect(draft.cancelDeadline, isNull);
    expect(draft.policyConfirmed, isTrue);
  });

  testWidgets('무료 전환은 이전 가격을 제거하고 문의 링크만 있어도 제출한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _enter(tester, 'price', '15000');
    await _tap(tester, 'free');
    expect(_key('price'), findsNothing);
    await _requiredFields(tester);
    await _enter(tester, 'contactLink', 'https://example.invalid/contact');
    await _tap(tester, 'submit');

    expect(calls.single.price, isNull);
    expect(calls.single.contactPhone, isNull);
    expect(calls.single.contactLink, 'https://example.invalid/contact');
    expect(calls.single.intro, isNull);
    expect(calls.single.notice, isNull);
  });

  testWidgets('양수 범위와 계좌·문의 채널의 형식을 검사한다', (tester) async {
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add));
    await _requiredFields(tester);
    await _enter(tester, 'price', '0');
    await _enter(tester, 'salesLimit', '2147483648');
    await _enter(tester, 'accountNumber', 'abc123');
    await _enter(tester, 'contactPhone', '1234');
    await _enter(tester, 'contactLink', 'file:///tmp/contact');
    await _tap(tester, 'submit');
    for (final id in [
      'price',
      'salesLimit',
      'accountNumber',
      'contactPhone',
      'contactLink',
    ]) {
      expect(_key('error_$id'), findsOneWidget);
    }
    expect(calls, isEmpty);
  });

  testWidgets('한국 시각으로 고른 마감은 공연 시작 시각까지 허용한다', (tester) async {
    final day = DateTime.now().toUtc().add(const Duration(days: 2));
    final start = DateTime.utc(day.year, day.month, day.day, 12, 30);
    final calls = <LiveTicketPageDraft>[];
    await tester.pumpWidget(_app(calls.add, start: start));
    await _tap(tester, 'free');
    await _requiredFields(tester);
    await _enter(tester, 'contactLink', 'https://example.invalid');

    await _pickDeadline(tester, day, const TimeOfDay(hour: 21, minute: 31));
    await _tap(tester, 'submit');
    expect(_key('error_cancelDeadline'), findsOneWidget);
    expect(calls, isEmpty);

    await _pickDeadline(tester, day, const TimeOfDay(hour: 21, minute: 30));
    await _tap(tester, 'submit');
    expect(calls.single.cancelDeadline, start);
    expect(calls.single.cancelDeadline!.isUtc, isTrue);
  });

  testWidgets('전송 중에는 입력과 제출 버튼을 잠근다', (tester) async {
    await tester.pumpWidget(_app((_) => fail('중복 제출'), submitting: true));
    expect(tester.widget<AppTextField>(_key('bankName')).enabled, isFalse);
    final button = tester.widget<AppButton>(_key('submit'));
    expect(button.onPressed, isNull);
    expect(button.loading, isTrue);
  });
}
