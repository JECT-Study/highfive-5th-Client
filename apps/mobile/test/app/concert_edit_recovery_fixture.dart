import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_management_failure.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/concert_update.dart';
import 'package:highfive/features/performances/presentation/providers/concert_edit_providers.dart';
import 'package:highfive/features/performances/presentation/view_models/concert_management_view_model.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_edit_view.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_page_header.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participant_remove_button.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/show_confirm_popup.dart';

import '../helpers/concert_delete_repository.dart';
import '../helpers/concert_http_adapter.dart';

class _SignedIn extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'fixture');
}

final recoveryDetail = FakeConcertRepository.sample.copyWith(
  status: ConcertStatus.preparing,
  myPermissions: const ConcertPermissions(
    isHostLeader: true,
    isTeamLeader: true,
  ),
);

class _Details extends FakeConcertEditRepository {
  _Details() : super(concerts: [recoveryDetail]);

  Completer<ConcertDetail>? pending;
  int reads = 0;
  int writes = 0;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    reads++;
    if (pending case final response?) return response.future;
    return super.fetchDetail(concertId);
  }

  @override
  Future<void> update(int concertId, ConcertUpdate update) async {
    writes++;
    await super.update(concertId, update);
  }
}

Finder get recoveryTitle => find.descendant(
  of: find.byKey(const ValueKey('concertEdit_title')),
  matching: find.byType(TextField),
);

Finder get recoverySave => find.byKey(const ValueKey('concertEdit_save'));
Finder get recoveryDelete => find.byKey(const ValueKey('concert_delete'));
Finder get _popupButtons => find.descendant(
  of: find.byType(ShowConfirmPopup),
  matching: find.byType(AppButton),
);

/// App/router/session composition stays mounted while editors are replaced.
class ConcertEditRecoveryFixture {
  ConcertEditRecoveryFixture(this.tester);

  final WidgetTester tester;
  final details = _Details();
  late final commands = TestConcertDeleteRepository(
    details,
    FakeConcertParticipantsRepository(),
  );
  late final wire = ConcertHttpAdapter((request) {
    if (holdRecovery) details.pending = Completer<ConcertDetail>();
    throw DioException(
      requestOptions: request,
      type: DioExceptionType.connectionTimeout,
    );
  });
  late ProviderContainer scope;
  late GoRouter router;
  bool holdRecovery = false;

  Future<void> mount() async {
    tester.view
      ..physicalSize = const Size(375, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(commands.endSession);
    commands.http.httpClientAdapter = wire;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvProvider.overrideWithValue(
            const AppEnv(
              flavor: Flavor.prod,
              apiBaseUrl: 'http://localhost',
              kakaoNativeAppKey: 'fixture',
              googleIosClientId: 'fixture',
              googleServerClientId: 'fixture',
            ),
          ),
          sessionProvider.overrideWith(_SignedIn.new),
          sessionConcertRepositoryProvider.overrideWithValue(commands),
          concertEditRepositoryProvider.overrideWithValue(details),
          concertEditTodayProvider.overrideWithValue(
            () => DateTime(2026, 11, 28),
          ),
        ],
        child: const HighfiveApp(),
      ),
    );
    final root = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    await root.read(sessionProvider.future);
    router = root.read(routerProvider);
    router.go(AppRoutes.showOf('12'));
    await tester.pumpAndSettle();
    scope = ProviderScope.containerOf(
      tester.element(find.byType(ConcertDetailView)),
    );
  }

  Future<void> openEditor() async {
    final editButton = find.descendant(
      of: find.byType(ConcertPageHeader),
      matching: find.byType(AppButton),
    );
    expect(editButton, findsOneWidget);
    await tester.ensureVisible(editButton);
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    expect(
      ProviderScope.containerOf(tester.element(find.byType(ConcertEditView))),
      same(scope),
    );
    expect(tester.widget<TextField>(recoveryTitle).enabled, isTrue);
  }

  Future<void> closeEditor() async {
    await tester.tap(find.byKey(const ValueKey('concertEdit_close')));
    await tester.pumpAndSettle();
    if (find.byType(ShowConfirmPopup).evaluate().isNotEmpty) {
      await tester.tap(_popupButtons.last);
      await tester.pumpAndSettle();
    }
    expect(find.byType(ConcertEditView), findsNothing);
    expect(find.byType(ConcertDetailView), findsOneWidget);
  }

  Future<void> failBandRemoval() async {
    for (final key in ['concert_participantsEdit', 'concert_remove_9001']) {
      final button = find.byKey(ValueKey(key));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
    expect(find.byType(ConcertParticipantRemovePopup), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(ConcertParticipantRemovePopup),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(
      scope.read(concertManagementViewModelProvider(12)).deleting,
      isFalse,
    );
    expect(wire.requests.single.method, 'DELETE');
    expect(wire.requests.single.path, contains('9001'));
    await dismissFailure();
    expect(
      (await commands.fetchParticipants(12)).teams.map((team) => team.bandId),
      [3, 9001],
    );
  }

  Future<void> failConcertDeletion() async {
    await tester.tap(recoveryDelete);
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons.last);
    await tester.pumpAndSettle();
    expect(scope.read(concertManagementViewModelProvider(12)).deleting, isTrue);
    expect(wire.requests.single.method, 'DELETE');
    expect(wire.requests.single.path, isNot(contains('9001')));
    await dismissFailure();
  }

  Future<void> dismissFailure() async {
    expect(
      scope.read(concertManagementViewModelProvider(12)).failure,
      ConcertManagementFailure.network,
    );
    expect(find.byType(ShowConfirmPopup), findsOneWidget);
    await tester.tap(_popupButtons);
    await tester.pumpAndSettle();
    expect(find.byType(ShowConfirmPopup), findsNothing);
  }

  Future<void> finishRead() async {
    final response = details.pending!;
    details.pending = null;
    response.complete(recoveryDetail);
    await tester.pumpAndSettle();
  }
}
