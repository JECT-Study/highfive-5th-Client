import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/recruit_inquiry_composition.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/features/performances/data/repositories/host_band_repository.dart';
import 'package:highfive/features/performances/models/host_band.dart';
import 'package:highfive/features/performances/presentation/providers/concert_creation_providers.dart';
import 'package:highfive/features/performances/presentation/widgets/host_band_picker_sheet.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_detail_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/empty_view.dart';

import '../helpers/recruit_post_detail_sample.dart';
import '../support/capture.dart';

const _fixture = HostBand(id: 2, name: '임시', genres: [], memberCount: 1);
const _leader = HostBand.authenticated(
  id: 7,
  name: '대표 밴드',
  genres: [],
  memberCount: 1,
);
const _second = HostBand.authenticated(
  id: 8,
  name: '두 번째 밴드',
  genres: [],
  memberCount: 1,
);

class _Chat extends Fake implements ChatRepository {
  final calls = <(String, String)>[];
  final response = Completer<String>();
  @override
  int get roleRevision => 0;
  @override
  Future<String> createInquiry({
    required String recruitPostId,
    required String bandId,
  }) {
    calls.add((recruitPostId, bandId));
    return response.future;
  }
}

class _Bands implements HostBandRepository {
  _Bands(this.fetch);
  final Future<List<HostBand>> Function() fetch;
  @override
  Future<List<HostBand>> fetchHostBands() => fetch();
}

class _Posts extends Fake implements RecruitPostRepository {
  _Posts(this.post);
  final RecruitPostDetail post;

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) async => post;
}

Future<({ProviderContainer scope, List<String> rooms})> _open(
  WidgetTester tester,
  ChatRepository? Function() repository, {
  RecruitPostDetail? detail,
  bool tapInquiry = true,
  HostBandRepository? bandRepository,
  List<HostBand> bands = const [_fixture, _leader, _second],
}) async {
  usePhoneSize(tester);
  final post = detail ?? recruitPostDetailSample();
  final rooms = <String>[];
  final scope = ProviderContainer.test(
    overrides: [
      recruitPostRepositoryProvider.overrideWithValue(_Posts(post)),
      hostBandRepositoryProvider.overrideWithValue(
        bandRepository ?? FakeHostBandRepository(bands: bands),
      ),
      chatRemoteRepositoryProvider.overrideWith((_) => repository()),
    ],
  );
  await tester.pumpWidget(
    capturable(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: RecruitInquiryComposition(
            recruitPostId: post.recruitPostId,
            onEdit: (_, _) async {},
            onBack: () {},
            onOpenRoom: rooms.add,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (tapInquiry) {
    await tester.tap(find.byKey(RecruitPostDetailView.inquireKey));
    await tester.pumpAndSettle();
  }
  return (scope: scope, rooms: rooms);
}

void main() {
  final next = find.byKey(HostBandPickerSheet.nextKey);
  testWidgets('대표 밴드로 한 번만 문의하고 서버가 돌려준 방으로 이동한다', (tester) async {
    final chat = _Chat();
    final result = await _open(tester, () => chat);
    expect(
      find.byKey(HostBandPickerSheet.optionKey(_fixture.id)),
      findsNothing,
    );
    expect(tester.widget<AppButton>(next).onPressed, isNull);
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(_second.id)));
    await tester.pump();
    await capture(tester, 'recruit_inquiry_band_selected');
    await tester.tap(next);
    await tester.tap(next);
    expect(chat.calls, [('5', '8')]);
    chat.response.complete('831');
    await tester.pumpAndSettle();
    expect(result.rooms, ['831']);
  });

  testWidgets('실제 대표 밴드가 하나면 문의를 누른 뒤에만 한 번 생성한다', (tester) async {
    final chat = _Chat();
    var fetches = 0;
    final result = await _open(
      tester,
      () => chat,
      bandRepository: _Bands(() async {
        fetches++;
        return [_fixture, _leader];
      }),
      tapInquiry: false,
    );
    expect(fetches, 0);
    expect(chat.calls, isEmpty);
    final inquire = find.byKey(RecruitPostDetailView.inquireKey);
    await tester.tap(inquire);
    await tester.tap(inquire);
    await tester.pump();
    expect(next, findsNothing);
    expect(chat.calls, [('5', '7')]);
    expect(fetches, 1);
    chat.response.complete('831');
    await tester.pumpAndSettle();
    expect(result.rooms, ['831']);
  });

  testWidgets('밴드를 조회하는 동안 계정이 바뀌면 어느 계정으로도 문의하지 않는다', (tester) async {
    final original = _Chat();
    var active = original;
    final bands = Completer<List<HostBand>>();
    final result = await _open(
      tester,
      () => active,
      bandRepository: _Bands(() => bands.future),
      tapInquiry: false,
    );
    await tester.tap(find.byKey(RecruitPostDetailView.inquireKey));
    active = _Chat();
    result.scope.invalidate(chatRemoteRepositoryProvider);
    bands.complete([_leader]);
    await tester.pumpAndSettle();
    expect(next, findsNothing);
    expect(original.calls, isEmpty);
    expect(active.calls, isEmpty);
    expect(result.rooms, isEmpty);
  });

  testWidgets('목록 응답 전에 공고를 닫으면 문의를 보내지 않는다', (tester) async {
    final chat = _Chat();
    final bands = Completer<List<HostBand>>();
    final result = await _open(
      tester,
      () => chat,
      bandRepository: _Bands(() => bands.future),
      tapInquiry: false,
    );
    await tester.tap(find.byKey(RecruitPostDetailView.inquireKey));
    await tester.pumpWidget(const SizedBox.shrink());
    bands.complete([_leader]);
    await tester.pumpAndSettle();
    expect(chat.calls, isEmpty);
    expect(result.rooms, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('선택 후 권한을 재확인하는 동안 공고를 닫으면 문의를 보내지 않는다', (tester) async {
    final chat = _Chat();
    final refreshed = Completer<List<HostBand>>();
    var fetches = 0;
    final result = await _open(
      tester,
      () => chat,
      bandRepository: _Bands(() {
        fetches++;
        return fetches == 1
            ? Future.value([_leader, _second])
            : refreshed.future;
      }),
    );
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(_second.id)));
    await tester.pump();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(fetches, 2);
    expect(chat.calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    refreshed.complete([_leader, _second]);
    await tester.pumpAndSettle();
    expect(chat.calls, isEmpty);
    expect(result.rooms, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('고른 밴드의 대표 권한이 회수되면 문의를 보내지 않는다', (tester) async {
    final chat = _Chat();
    var leaders = [_leader, _second];
    final result = await _open(
      tester,
      () => chat,
      bandRepository: _Bands(() async => leaders),
    );
    await tester.tap(find.byKey(HostBandPickerSheet.optionKey(_second.id)));
    await tester.pump();
    leaders = [_leader];
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.byType(ChatStatus), findsOneWidget);
    expect(chat.calls, isEmpty);
    expect(result.rooms, isEmpty);
  });

  testWidgets('목업 밴드만 있으면 문의할 수 없고 닫아도 생성하지 않는다', (tester) async {
    final chat = _Chat();
    final result = await _open(tester, () => chat, bands: [_fixture]);
    expect(next, findsNothing);
    expect(find.byType(EmptyView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(result.rooms, isEmpty);
    expect(chat.calls, isEmpty);
  });

  testWidgets('선택 도중 계정이 바뀌면 이전 밴드 목록을 숨긴다', (tester) async {
    final original = _Chat();
    var active = original;
    final result = await _open(tester, () => active);
    active = _Chat();
    result.scope.invalidate(chatRemoteRepositoryProvider);
    await tester.pumpAndSettle();
    expect(next, findsNothing);
    expect(find.byType(ChatStatus), findsOneWidget);
    expect(original.calls, isEmpty);
    expect(active.calls, isEmpty);
  });

  testWidgets('생성 요청 중 세션이 끝나면 늦은 결과로 이동하지 않는다', (tester) async {
    _Chat? active = _Chat();
    final original = active;
    final result = await _open(tester, () => active, bands: [_leader]);
    expect(next, findsNothing);
    expect(original.calls, [('5', '7')]);
    active = null;
    result.scope.invalidate(chatRemoteRepositoryProvider);
    original.response.complete('831');
    await tester.pumpAndSettle();
    expect(result.rooms, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('인증된 채팅 저장소가 없으면 밴드 선택을 열지 않는다', (tester) async {
    await _open(tester, () => null);
    expect(next, findsNothing);
    expect(find.byType(ChatStatus), findsOneWidget);
  });

  for (final reason in [
    ChatFailure.postClosed,
    ChatFailure.forbidden,
    ChatFailure.ownPost,
  ]) {
    testWidgets('서버가 ${reason.name}로 거부하면 사유를 보이고 이동하지 않는다', (tester) async {
      final chat = _Chat();
      final result = await _open(tester, () => chat, bands: [_leader]);
      expect(next, findsNothing);
      chat.response.completeError(ChatException(reason));
      await tester.pumpAndSettle();
      final status = tester.widget<ChatStatus>(find.byType(ChatStatus));
      expect((status.error as ChatException).reason, reason);
      expect(result.rooms, isEmpty);
    });
  }

  for (final (scenario, detail) in [
    ('마감', recruitPostDetailSample(closed: true, canInquire: true)),
    ('권한 없음', recruitPostDetailSample(canInquire: false)),
    ('로컬 공고 ID', recruitPostDetailSample(recruitPostId: -5)),
    (
      '양수 목업 공고',
      recruitPostDetailSample(recruitPostId: 990101, isFixture: true),
    ),
  ]) {
    testWidgets('$scenario 공고에서는 문의를 시작하지 않는다', (tester) async {
      final chat = _Chat();
      await _open(tester, () => chat, detail: detail);
      expect(next, findsNothing);
      expect(chat.calls, isEmpty);
      expect(
        tester
            .widget<AppButton>(find.byKey(RecruitPostDetailView.inquireKey))
            .onPressed,
        isNull,
      );
    });
  }
}
