import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_preview.dart';
import 'package:highfive/features/bands/models/joined_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_join_view_model.dart';
import 'package:highfive/features/bands/presentation/views/band_invite_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_preview_summary.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

const BandPreview _band = (
  id: 12,
  name: '소음공장',
  profileImageUrl: null,
  leaderNickname: '김스피커',
  genres: ['록', '인디'],
  careerLevel: '1~3년 연주',
  introduction: '홍대에서 활동하는 4인조 록 밴드예요.',
);

class _Repository implements BandJoinRepository {
  final previews = <String>[];
  final joins = <String>[];
  Future<BandPreview> Function()? findBand;
  Future<JoinedBand> Function()? register;

  @override
  Future<BandPreview> preview(String inviteCode) {
    previews.add(inviteCode);
    return findBand?.call() ?? Future.value(_band);
  }

  @override
  Future<JoinedBand> join(String inviteCode) {
    joins.add(inviteCode);
    return register?.call() ?? Future.value((id: _band.id, name: _band.name));
  }
}

void main() {
  final join = find.byKey(BandInviteView.joinButtonKey);
  final cancel = find.byKey(BandInviteView.cancelButtonKey);
  final retry = find.byKey(BandInviteView.retryButtonKey);
  late _Repository repository;
  late ProviderContainer container;
  late List<int?> joined;
  late int cancelled;
  late SessionExpiry expiry;

  setUp(() {
    repository = _Repository();
    expiry = SessionExpiry();
    joined = [];
    cancelled = 0;
    container = ProviderContainer.test(
      overrides: [
        bandJoinRepositoryProvider.overrideWithValue(repository),
        bandSessionExpiryProvider.overrideWithValue(expiry),
      ],
    );
  });

  Future<void> open(WidgetTester tester, [String code = 'K7QX']) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.concertDark,
          home: BandInviteView(
            code: code,
            onCancel: () => cancelled++,
            onMembershipConfirmed: (id) async {
              joined.add(id);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('온보딩 입력과 분리해 한 번만 미리 보고 합류는 사용자가 결정한다', (tester) async {
    container.listen(bandJoinViewModelProvider, (_, _) {});
    container.read(bandJoinViewModelProvider.notifier).changeCode('B123');
    final response = Completer<BandPreview>();
    repository.findBand = () => response.future;
    await open(tester);
    expect(find.byType(LoadingView), findsOneWidget);
    expect(join, findsNothing);
    response.complete(_band);
    await tester.pumpAndSettle();
    await open(tester);
    expect(repository.previews, ['K7QX']);
    expect(
      tester.widget<BandPreviewSummary>(find.byType(BandPreviewSummary)).band,
      _band,
    );
    expect(container.read(bandJoinViewModelProvider).code, 'B123');
    await tester.tap(cancel);
    expect(cancelled, 1);
    expect(repository.joins, isEmpty);
  });

  testWidgets('연속 합류와 처리 중 뒤로 가기를 막고 응답의 밴드 ID로 한 번만 이동한다', (tester) async {
    final result = Completer<JoinedBand>();
    repository.register = () => result.future;
    await open(tester);
    await tester.tap(join);
    await tester.tap(join);
    await tester.pump();
    await tester.binding.handlePopRoute();
    expect(cancelled, isZero);
    expect(tester.widget<AppButton>(join).loading, isTrue);
    expect(tester.widget<AppButton>(cancel).onPressed, isNull);
    expect(repository.joins, ['K7QX']);
    result.complete((id: _band.id, name: _band.name));
    await tester.pump();
    await open(tester);
    expect(joined, [_band.id]);
  });

  for (final reason in [
    BandFailureReason.alreadyMember,
    BandFailureReason.inviteNotFound,
  ]) {
    testWidgets('초대 거절(${reason.name})은 재전송 없이 닫을 수 있다', (tester) async {
      repository.findBand = () async => throw BandFailure(reason);
      await open(tester);
      expect(find.byType(ErrorView), findsOneWidget);
      expect(join, findsNothing);
      expect(retry, findsNothing);
      await tester.binding.handlePopRoute();
      if (reason == BandFailureReason.alreadyMember) {
        expect(joined, [null]);
      } else {
        expect(cancelled, 1);
      }
      expect(repository.joins, isEmpty);
    });
  }

  testWidgets('길거나 잘못된 링크 코드를 잘라 다른 밴드로 요청하지 않는다', (tester) async {
    await open(tester, 'K7QX99');
    expect(repository.previews, isEmpty);
    expect(join, findsNothing);
    expect(retry, findsNothing);
    await tester.tap(cancel);
    expect(cancelled, 1);
  });

  testWidgets('작은 화면에서 긴 소개가 있어도 합류와 취소가 보인다', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository.findBand = () async => (
      id: _band.id,
      name: _band.name,
      profileImageUrl: null,
      leaderNickname: _band.leaderNickname,
      genres: _band.genres,
      careerLevel: _band.careerLevel,
      introduction: _band.introduction * 20,
    );
    await open(tester);
    expect(join.hitTestable(), findsOneWidget);
    expect(cancel.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('조회 실패를 다시 시도해도 합류하지 않는다', (tester) async {
    repository.findBand = () async =>
        throw const BandFailure(BandFailureReason.network);
    await open(tester);
    repository.findBand = null;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(repository.previews, ['K7QX', 'K7QX']);
    expect(repository.joins, isEmpty);
    expect(join, findsOneWidget);
  });

  testWidgets('합류 응답이 유실되면 재시도로 상태를 먼저 확인하고 자동 합류하지 않는다', (tester) async {
    await open(tester);
    repository.register = () async =>
        throw const BandFailure(BandFailureReason.network);
    await tester.tap(join);
    await tester.pumpAndSettle();
    repository.findBand = () async =>
        throw const BandFailure(BandFailureReason.alreadyMember);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(repository.previews, ['K7QX', 'K7QX']);
    expect(repository.joins, ['K7QX']);
    expect(join, findsNothing);
    expect(retry, findsNothing);
    await tester.tap(cancel);
    expect(joined, [null]);
    expect(repository.joins, hasLength(1));
  });

  testWidgets('코드가 바뀌면 이전 조회 실패가 새 초대나 세션에 영향을 주지 않는다', (tester) async {
    final expired = <String>[];
    final subscription = expiry.stream.listen(expired.add);
    addTearDown(subscription.cancel);
    final old = Completer<BandPreview>();
    repository.findBand = () => old.future;
    await open(tester);
    repository.findBand = null;
    await open(tester, 'AB12');
    old.completeError(const BandFailure(BandFailureReason.userNotFound));
    await tester.pumpAndSettle();
    expect(expired, isEmpty);
    expect(repository.previews, ['K7QX', 'AB12']);
    await tester.tap(join);
    await tester.pump();
    expect(repository.joins, ['AB12']);
    expect(joined, [_band.id]);
  });

  testWidgets('화면이 닫힌 뒤 끝난 합류는 이동하지 않는다', (tester) async {
    final response = Completer<JoinedBand>();
    repository.register = () => response.future;
    await open(tester);
    await tester.tap(join);
    await tester.pumpWidget(const SizedBox.shrink());
    response.complete((id: _band.id, name: _band.name));
    await tester.pump();
    expect(joined, isEmpty);
  });
}
