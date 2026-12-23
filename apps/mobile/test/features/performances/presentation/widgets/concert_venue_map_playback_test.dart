import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_venue_map.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../../../helpers/concert_map_channels.dart';

class _Preview {
  _Preview(this.tester, {this.embedded = true, this.onPlayback, this.onPin}) {
    // WidgetTester는 앱을 실행하지 않아 초기 lifecycleState가 null이다.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    channel = ConcertMapChannels(
      tester,
      onPlayback: (id, method) async {
        calls.add((id, method));
        await onPlayback?.call(method);
      },
      onPin: onPin,
    );
    addTearDown(scroll.dispose);
  }

  final WidgetTester tester;
  final bool embedded;
  final Future<void> Function(String)? onPlayback;
  final Future<void> Function()? onPin;
  final scroll = ScrollController();
  final calls = <(int, String)>[];
  late final ConcertMapChannels channel;

  List<String> get commands => [for (final call in calls) call.$2];

  Future<void> mount({bool visible = true, double latitude = 37.55}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: CustomScrollView(
            controller: scroll,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 200)),
              SliverVisibility(
                visible: visible,
                maintainState: true,
                sliver: SliverToBoxAdapter(
                  child: SizedBox(
                    height: 120,
                    child: ConcertVenueMap(
                      nativeAppKey: tester.testDescription,
                      embedded: embedded,
                      venue: ConcertVenue(
                        name: '공연장',
                        address: '서울',
                        latitude: latitude,
                        longitude: 126.92,
                      ),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 2400)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> ready() async {
    await mount();
    channel.signalReady();
    await tester.pumpAndSettle();
  }

  Future<TestGesture> drag() async {
    final gesture = await tester.startGesture(const Offset(100, 440));
    await gesture.moveBy(const Offset(0, -60));
    await gesture.moveBy(const Offset(0, -50));
    await tester.pump();
    return gesture;
  }
}

void main() {
  const ios = TargetPlatformVariant({TargetPlatform.iOS});

  testWidgets('iOS 정보 지도 위에서 밀면 관성까지 한 번만 멈추고 같은 지도와 핀을 재개한다', (tester) async {
    final preview = _Preview(tester);
    await preview.ready();
    final map = tester.widget<KakaoMap>(find.byType(KakaoMap));
    await tester.fling(find.byType(KakaoMap), const Offset(0, -120), 1250);
    await tester.pump();
    final atRelease = preview.scroll.offset;
    expect(preview.scroll.position.isScrollingNotifier.value, isTrue);
    expect(preview.commands, ['pause']);
    await tester.pump(const Duration(milliseconds: 32));
    expect(preview.scroll.offset, greaterThan(atRelease));
    expect(preview.commands, ['pause']);
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
    // 관성으로 화면 밖까지 이동한 지도를 다시 노출해 재생성 여부도 확인한다.
    preview.scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.widget<KakaoMap>(find.byType(KakaoMap)), same(map));
    expect(preview.channel.views, hasLength(1));
    expect(preview.channel.pins, 1);
  }, variant: ios);

  testWidgets('작은 지도를 누르면 움직일 수 있는 큰 지도가 열리고, 닫으면 멈췄던 같은 지도를 재개한다', (
    tester,
  ) async {
    final preview = _Preview(tester);
    await preview.ready();
    final small = preview.channel.views.single;
    final map = tester.widget<KakaoMap>(find.byType(KakaoMap));

    await tester.tap(find.byKey(ConcertVenueMap.expandKey));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(preview.channel.views, hasLength(2));
    preview.channel.signalReady(id: preview.channel.views.last);
    await tester.pumpAndSettle();
    final full = find.byWidgetPredicate(
      (widget) => widget is KakaoMap && widget.forceGesture,
    );
    expect(full, findsOneWidget);
    expect(tester.getSize(full).width, 800);
    expect(preview.channel.pins, 2);
    expect(preview.calls, [(small, 'pause')]);
    // 큰 지도에서는 다시 여는 영역이 지도 조작을 가리지 않는다.
    expect(find.byKey(ConcertVenueMap.expandKey).hitTestable(), findsNothing);

    await tester.tap(find.byKey(ConcertVenueMap.closeKey));
    await tester.pumpAndSettle();
    expect(tester.widget<KakaoMap>(find.byType(KakaoMap)), same(map));
    expect(preview.calls, [(small, 'pause'), (small, 'resume')]);
  }, variant: ios);

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('${platform.name} 적용 대상 밖의 지도는 세로 스크롤로 엔진을 제어하지 않는다', (
      tester,
    ) async {
      final preview = _Preview(
        tester,
        embedded: platform == TargetPlatform.android,
      );
      await preview.ready();
      final drag = await preview.drag();
      expect(preview.scroll.offset, greaterThan(0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(preview.commands, isEmpty);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('핀 등록 중 시작한 이동은 건너뛰고 다음 스크롤부터 제어한다', (tester) async {
    final pin = Completer<void>();
    final preview = _Preview(tester, onPin: () => pin.future);
    await preview.mount();
    preview.channel.signalReady();
    await tester.pump();
    final first = await preview.drag();
    pin.complete();
    await tester.pump();
    await tester.pump();
    expect(preview.commands, isEmpty);
    await first.up();
    await tester.pumpAndSettle();
    final second = await preview.drag();
    expect(preview.commands, ['pause']);
    await second.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
  }, variant: ios);

  testWidgets('이전 정지 요청 중 다시 밀면 중간 재개 없이 마지막 정지점에서만 재개한다', (tester) async {
    final paused = Completer<void>();
    final preview = _Preview(
      tester,
      onPlayback: (method) async {
        if (method == 'pause') await paused.future;
      },
    );
    await preview.ready();
    final first = await preview.drag();
    await first.up();
    await tester.pumpAndSettle();
    final second = await preview.drag();
    paused.complete();
    await tester.pump();
    expect(preview.commands, ['pause']);
    await second.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
  }, variant: ios);

  testWidgets(
    '숨은 탭에서는 지도를 만들지 않고 처음 보일 때 한 번만 만든다',
    (tester) async {
      final preview = _Preview(tester);
      await preview.mount(visible: false);
      await tester.pump();
      expect(preview.channel.sdkCalls, isEmpty);
      expect(preview.channel.views, isEmpty);

      await preview.mount();
      await tester.pump();
      preview.channel.signalReady();
      await tester.pumpAndSettle();
      expect(preview.channel.pins, 1);

      // 한 번 만든 지도는 다시 숨겨도 유지한다.
      await preview.mount(visible: false);
      await tester.pumpAndSettle();
      await preview.mount();
      await tester.pumpAndSettle();
      expect(preview.channel.views, hasLength(1));
      expect(preview.channel.pins, 1);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('정지한 지도를 숨기면 다른 탭의 이동을 무시하고 복귀한 뒤 재개한다', (tester) async {
    final preview = _Preview(tester);
    await preview.ready();
    final drag = await preview.drag();
    await preview.mount(visible: false);
    await drag.up();
    await tester.pumpAndSettle();
    final other = await preview.drag();
    await other.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause']);
    await preview.mount();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
    expect(preview.channel.views, hasLength(1));
  }, variant: ios);

  for (final covered in [false, true]) {
    testWidgets(
      '${covered ? '다른 화면에 덮인' : '다른 탭에 숨은'} 지도는 멈추고 돌아오면 같은 지도를 재개한다',
      (tester) async {
        final preview = _Preview(tester);
        await preview.ready();
        expect(preview.commands, isEmpty);
        final navigator = Navigator.of(tester.element(find.byType(KakaoMap)));
        if (covered) {
          unawaited(
            navigator.push<void>(
              MaterialPageRoute(builder: (_) => const SizedBox.expand()),
            ),
          );
        } else {
          await preview.mount(visible: false);
        }
        await tester.pumpAndSettle();
        expect(preview.commands, ['pause']);

        // 가려진 동안 앱을 나갔다 오면 iOS 플러그인이 엔진을 직접 켠다.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        preview.channel.signal('onMapPaused');
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        preview.channel.signal('onMapResumed');
        await tester.pumpAndSettle();
        expect(preview.commands, ['pause', 'pause']);

        covered ? navigator.pop() : await preview.mount();
        await tester.pumpAndSettle();
        expect(preview.commands, ['pause', 'pause', 'resume']);
        expect(preview.channel.views, hasLength(1));
        expect(preview.channel.pins, 1);
      },
      variant: ios,
    );
  }

  testWidgets('앱이 비활성일 때 이동이 끝나면 네이티브 자동 재개와 중복 호출하지 않는다', (tester) async {
    final preview = _Preview(tester);
    await preview.ready();
    final drag = await preview.drag();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    preview.channel.signal('onMapPaused');
    await drag.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause']);
    preview.channel.signal('onMapResumed');
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause']);
    final next = await preview.drag();
    await next.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'pause', 'resume']);
  }, variant: ios);

  testWidgets('장소가 바뀌면 늦게 끝난 정지 신호가 이전 지도를 재개하지 않는다', (tester) async {
    final pause = Completer<void>();
    final preview = _Preview(tester, onPlayback: (_) => pause.future);
    await preview.ready();
    final firstId = preview.channel.views.single;
    final drag = await preview.drag();
    await preview.mount(latitude: 37.56);
    await drag.up();
    pause.complete();
    await tester.pump();
    final nextId = preview.channel.views.last;
    expect(nextId, isNot(firstId));
    preview.channel.signalReady(id: nextId);
    await tester.pumpAndSettle();
    final next = await preview.drag();
    await next.up();
    await tester.pumpAndSettle();
    expect(preview.calls, [
      (firstId, 'pause'),
      (nextId, 'pause'),
      (nextId, 'resume'),
    ]);
  }, variant: ios);

  testWidgets('재개에 실패한 지도는 멈춘 채 남기지 않고 기존 재시도로 복구한다', (tester) async {
    final preview = _Preview(
      tester,
      onPlayback: (method) async {
        if (method == 'resume') throw PlatformException(code: 'unavailable');
      },
    );
    await preview.ready();
    final drag = await preview.drag();
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsOneWidget);
    tester.widget<ErrorView>(find.byType(ErrorView)).onAction();
    await tester.pump();
    await tester.pump();
    preview.channel.signalReady(id: preview.channel.views.last);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsNothing);
    expect(preview.channel.pins, 2);
  }, variant: ios);

  testWidgets('재개 응답을 기다리는 중 새 이동이 시작되면 순서대로 다시 정지한다', (tester) async {
    final resumed = Completer<void>();
    final preview = _Preview(
      tester,
      onPlayback: (method) async {
        if (method == 'resume') await resumed.future;
      },
    );
    await preview.ready();
    final first = await preview.drag();
    await first.up();
    await tester.pumpAndSettle();
    final next = await preview.drag();
    expect(preview.commands, ['pause', 'resume']);
    resumed.complete();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume', 'pause']);
    await next.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume', 'pause', 'resume']);
  }, variant: ios);

  testWidgets('정지에 실패해도 핀과 지도를 보존하고 스크롤 종료 시 재개한다', (tester) async {
    final preview = _Preview(
      tester,
      onPlayback: (method) async {
        if (method == 'pause') throw PlatformException(code: 'not-ready');
      },
    );
    await preview.ready();
    final drag = await preview.drag();
    await tester.pump();
    expect(preview.commands, ['pause']);
    await drag.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
    expect(find.byType(KakaoMap), findsOneWidget);
    expect(preview.channel.pins, 1);
  }, variant: ios);

  testWidgets('화면 폐기 후 완료된 지도 정지 요청은 재개하지 않는다', (tester) async {
    final pending = Completer<void>();
    final preview = _Preview(tester, onPlayback: (_) => pending.future);
    await preview.ready();
    final drag = await preview.drag();
    await tester.pumpWidget(const SizedBox.shrink());
    await drag.up();
    pending.complete();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause']);
    expect(tester.takeException(), isNull);
  }, variant: ios);

  testWidgets('iOS에서 자동 재개된 뒤 도착한 이전 재개 실패로 지도를 없애지 않는다', (tester) async {
    final response = Completer<void>();
    final preview = _Preview(
      tester,
      onPlayback: (method) async {
        if (method == 'resume') await response.future;
      },
    );
    await preview.ready();
    final drag = await preview.drag();
    await drag.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    preview.channel.signal('onMapPaused');
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    preview.channel.signal('onMapResumed');
    await tester.pump();
    response.completeError(PlatformException(code: 'interrupted'));
    await tester.pumpAndSettle();
    expect(find.byType(KakaoMap), findsOneWidget);
    expect(find.byType(ErrorView), findsNothing);
    expect(preview.channel.pins, 1);
  }, variant: ios);

  testWidgets('자동 이동 도중 다른 화면이 열리면 복귀 전까지 재개하지 않는다', (tester) async {
    final preview = _Preview(tester);
    await preview.ready();
    final navigator = Navigator.of(tester.element(find.byType(KakaoMap)));
    final move = preview.scroll.animateTo(
      100,
      duration: const Duration(milliseconds: 300),
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(preview.scroll.offset, greaterThan(0));
    expect(preview.commands, ['pause']);
    // 아래 화면의 ticker가 살아 있는 동안에도 현재 라우트만 재생해야 한다.
    final popped = navigator.push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, _, _) => const SizedBox.expand(),
      ),
    );
    await tester.pumpAndSettle();
    await move;
    expect(preview.scroll.offset, 100);
    expect(preview.commands, ['pause']);
    navigator.pop();
    await tester.pumpAndSettle();
    await popped;
    expect(preview.commands, ['pause', 'resume']);
    expect(preview.channel.views, hasLength(1));
  }, variant: ios);

  testWidgets('비활성 진입과 겹쳐 실패한 재개는 앱 복귀 시 다시 맞춘다', (tester) async {
    final first = Completer<void>();
    var interrupt = true;
    final preview = _Preview(
      tester,
      onPlayback: (method) async {
        if (interrupt && method == 'resume') {
          interrupt = false;
          await first.future;
        }
      },
    );
    await preview.ready();
    final drag = await preview.drag();
    await drag.up();
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    first.completeError(PlatformException(code: 'interrupted'));
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(preview.commands, ['pause', 'resume', 'resume']);
    expect(find.byType(KakaoMap), findsOneWidget);
    expect(preview.channel.views, hasLength(1));
  }, variant: ios);
}
