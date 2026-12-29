import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/models/live_entry.dart';
import 'package:highfive/features/entry/presentation/widgets/live_entry_scanner.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const _valid = '0123456789abcdefABCDEF0123456789';

class _Camera extends MobileScannerPlatform {
  final captures = StreamController<BarcodeCapture>.broadcast();
  var starts = 0;
  Completer<void>? permission;
  var releases = 0;
  bool denied = false;

  @override
  Stream<BarcodeCapture> get barcodesStream => captures.stream;
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    starts++;
    await permission?.future;
    if (denied) {
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      );
    }
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.unavailable,
      size: Size(320, 480),
      numberOfCameras: 1,
    );
  }

  @override
  Widget buildCameraView() => const SizedBox.expand();
  @override
  Future<void> stop() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async {
    releases++;
  }

  void emit(String raw, {BarcodeFormat format = BarcodeFormat.qrCode}) =>
      captures.add(
        BarcodeCapture(
          barcodes: [Barcode(rawValue: raw, format: format)],
        ),
      );
}

void main() {
  late _Camera camera;
  late MobileScannerPlatform original;
  late List<String> scanned;
  late int closes;

  setUp(() {
    original = MobileScannerPlatform.instance;
    MobileScannerPlatform.instance = camera = _Camera();
    scanned = [];
    closes = 0;
  });
  tearDown(() async {
    MobileScannerPlatform.instance = original;
    await camera.captures.close();
  });

  Future<void> open(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LiveEntryScanner(
          status: const LiveEntryStatus(
            confirmedCount: 4,
            enteredCount: 0,
            salesLimit: 6,
            overLimit: false,
          ),
          onScan: scanned.add,
          onClose: () => closes++,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('QR 원문 토큰만 입장으로 전달하고 연속 감지는 한 번만 처리한다', (tester) async {
    await open(tester);
    final reminder = find.byKey(const ValueKey('live_entry_scan_payment'));
    expect(
      tester.getRect(reminder).bottom,
      lessThan(tester.getRect(find.byType(MobileScanner)).top),
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.concertDark.backgroundNormal,
    );
    camera.emit('https://example.invalid/$_valid');
    camera.emit(' $_valid');
    camera.emit('$_valid\n');
    camera.emit(_valid, format: BarcodeFormat.code128);
    camera.captures.add(
      const BarcodeCapture(
        barcodes: [
          Barcode(format: BarcodeFormat.qrCode, rawValue: _valid),
          Barcode(
            format: BarcodeFormat.qrCode,
            rawValue: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(scanned, isEmpty);
    camera.emit(_valid);
    camera.emit(_valid);
    await tester.pumpAndSettle();
    expect(scanned, [_valid]);
    expect(find.byType(MobileScanner), findsNothing);
  });

  testWidgets('카메라 권한 거부 후 명시적으로 다시 시도할 수 있다', (tester) async {
    camera.denied = true;
    await open(tester);
    final retry = find.byKey(const ValueKey('entry_camera_retry'));
    expect(retry, findsOneWidget);
    expect(scanned, isEmpty);
    camera.denied = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    camera.emit(_valid);
    await tester.pumpAndSettle();
    expect(scanned, [_valid]);
  });

  testWidgets('다른 경로와 백그라운드에서 카메라를 해제하고 복귀하면 다시 연다', (tester) async {
    await open(tester);
    expect(find.byType(MobileScanner), findsOneWidget);
    expect(camera.starts, 1);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push<void>(MaterialPageRoute(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MobileScanner, skipOffstage: false), findsNothing);
    expect(camera.releases, 1);
    camera.emit(_valid);
    await tester.pump();
    navigator.pop();
    await tester.pumpAndSettle();
    expect(camera.starts, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(camera.releases, 2);
    camera.emit(_valid);
    await tester.pump();
    expect(scanned, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(camera.starts, 3);
    camera.emit(_valid);
    await tester.pumpAndSettle();
    expect(scanned, [_valid]);
  });

  testWidgets('권한 창이 떠 있는 동안 감지를 무시하고 기존 카메라로 복귀한다', (tester) async {
    camera.permission = Completer<void>();
    await open(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(camera.releases, 0);
    camera.permission!.complete();
    await tester.pumpAndSettle();
    camera.emit(_valid);
    await tester.pump();
    expect(scanned, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(camera.starts, 1);
    camera.emit(_valid);
    await tester.pumpAndSettle();
    expect(scanned, [_valid]);
  });

  testWidgets('카메라 오류 뒤 화면에서 다시 스캔할 수 있다', (tester) async {
    await open(tester);
    camera.captures.addError(Exception('camera disconnected'));
    await tester.pumpAndSettle();
    expect(camera.releases, 1);
    await tester.tap(find.byKey(const ValueKey('entry_camera_retry')));
    await tester.pumpAndSettle();
    camera.emit(_valid);
    await tester.pumpAndSettle();
    expect(scanned, [_valid]);
  });

  testWidgets('닫은 뒤 늦게 도착한 QR을 무시한다', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('닫기'));
    camera.emit(_valid);
    await tester.pumpAndSettle();
    expect(closes, 1);
    expect(scanned, isEmpty);
  });
}
