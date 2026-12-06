import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/auth/data/repositories/terms_repository.dart';
import 'package:highfive/features/auth/data/services/terms_service.dart';
import 'package:highfive/features/auth/models/term.dart';
import 'package:highfive/features/auth/models/terms_failure.dart';
import 'package:highfive/features/auth/presentation/providers/terms_providers.dart';
import 'package:highfive/features/auth/presentation/views/term_document_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

/// 목록 응답을 테스트가 [responses]에서 차례로 꺼낸다.
class _FakeTermsRepository extends TermsRepository {
  _FakeTermsRepository(this.responses) : super(TermsService(Dio()));

  final List<Future<List<Term>> Function()> responses;
  int calls = 0;

  @override
  Future<List<Term>> fetchTerms() => responses[calls++]();
}

const _terms = [
  Term(id: 1, code: 'SERVICE', title: '서비스 이용약관', required: true),
  Term(id: 2, code: 'PRIVACY', title: '개인정보 수집·이용', required: true),
];

Future<void> _pump(WidgetTester tester, _FakeTermsRepository repository) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [termsRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TermDocumentView(
            code: TermDocumentView.privacyCode,
            title: '개인정보 처리방침',
          ),
        ),
      ),
    );

void main() {
  test('코드로 약관을 찾고, 없으면 null이다', () async {
    final container = ProviderContainer.test(
      overrides: [
        termsRepositoryProvider.overrideWithValue(
          _FakeTermsRepository([() async => _terms, () async => _terms]),
        ),
      ],
    );

    expect((await container.read(termByCodeProvider('PRIVACY').future))?.id, 2);
    expect(
      await container.read(termByCodeProvider('MARKETING').future),
      isNull,
    );
  });

  testWidgets('받는 동안 로딩, 본문 주소가 없으면 준비 중 안내를 보이고 서버 제목을 쓴다', (tester) async {
    final response = Completer<List<Term>>();
    await _pump(tester, _FakeTermsRepository([() => response.future]));

    expect(find.byType(LoadingView), findsOneWidget);

    response.complete(_terms);
    await tester.pumpAndSettle();

    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text(_terms[1].title), findsOneWidget);
  });

  testWidgets('목록을 못 받으면 다시 시도로 다시 받는다', (tester) async {
    final repository = _FakeTermsRepository([
      () async => throw const TermsFailure(TermsFailureReason.network),
      () async => _terms,
    ]);
    await _pump(tester, repository);
    await tester.pumpAndSettle();

    expect(find.byType(ErrorView), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.calls, 2);
    expect(find.byType(EmptyView), findsOneWidget);
  });
}
