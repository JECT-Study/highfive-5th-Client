import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/show/show_top_bar.dart';

/// 사용자가 연 스캐너 한 번당 입장권 한 장만 전달한다.
class LiveEntryScanner extends StatefulWidget {
  const LiveEntryScanner({
    super.key,
    required this.onScan,
    required this.onClose,
  });

  final ValueChanged<String> onScan;
  final VoidCallback onClose;

  @override
  State<LiveEntryScanner> createState() => _LiveEntryScannerState();
}

class _LiveEntryScannerState extends State<LiveEntryScanner>
    with WidgetsBindingObserver {
  static final _token = RegExp(r'^[A-Fa-f0-9]{32}$');
  MobileScannerController? _camera;
  AppLifecycleState? _lifecycle = WidgetsBinding.instance.lifecycleState;
  var _routeVisible = false;
  var _invalid = false;
  var _finished = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = ModalRoute.isCurrentOf(context) == true;
    _syncCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _lifecycle = state;
      _syncCamera();
    });
  }

  void _releaseCamera() {
    final camera = _camera;
    _camera = null;
    if (camera != null) unawaited(camera.dispose());
  }

  void _syncCamera() {
    // 최초 권한 창으로 잠시 inactive가 되어도 진행 중인 요청은 유지한다.
    final requesting =
        _lifecycle == AppLifecycleState.inactive &&
        _camera?.value.isStarting == true;
    if (!_routeVisible ||
        _finished ||
        (_lifecycle != AppLifecycleState.resumed && !requesting)) {
      _releaseCamera();
      return;
    }
    if (_failed || _camera != null) return;
    final camera = _camera = MobileScannerController(
      autoStart: false,
      formats: const [BarcodeFormat.qrCode],
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _camera != camera) return;
      try {
        await camera.start();
      } on Exception {
        _cameraFailed(camera);
      }
    });
  }

  void _cameraFailed(MobileScannerController camera) {
    if (!mounted || _camera != camera) return;
    setState(() {
      _failed = true;
      _releaseCamera();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _releaseCamera();
    super.dispose();
  }

  void _detect(MobileScannerController camera, BarcodeCapture capture) {
    if (!mounted ||
        _finished ||
        _camera != camera ||
        !camera.value.isRunning ||
        _lifecycle != AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final tokens = <String>{};
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (barcode.format == BarcodeFormat.qrCode &&
          raw != null &&
          _token.hasMatch(raw)) {
        tokens.add(raw);
      }
    }
    if (tokens.length == 1) {
      setState(() => _finished = true);
      _releaseCamera();
      widget.onScan(tokens.single);
    } else if (!_invalid && capture.barcodes.isNotEmpty) {
      setState(() => _invalid = true);
    }
  }

  void _close() {
    if (_finished) return;
    setState(() => _finished = true);
    _releaseCamera();
    widget.onClose();
  }

  Widget _error(bool denied) => ErrorView(
    message: denied
        ? '기기 설정에서 카메라 접근을 허용한 뒤 다시 시도해 주세요.'
        : '카메라를 사용할 수 없어요. 다시 시도하거나 스캔 화면을 닫아 주세요.',
    actionLabel: '다시 시도',
    actionKey: const ValueKey('entry_camera_retry'),
    onAction: () => setState(() {
      _releaseCamera();
      _failed = false;
      _syncCamera();
    }),
  );

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return Scaffold(
      appBar: EntryTopBar(
        title: '입장권 QR 스캔',
        closeTooltip: '닫기',
        onClose: _close,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _failed
                  ? _error(false)
                  : camera == null
                  ? const SizedBox.expand()
                  : MobileScanner(
                      key: ObjectKey(camera),
                      controller: camera,
                      onDetect: (capture) => _detect(camera, capture),
                      onDetectError: (_, _) => _cameraFailed(camera),
                      errorBuilder: (context, error) => _error(
                        error.errorCode ==
                            MobileScannerErrorCode.permissionDenied,
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.x4),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _invalid
                      ? '입장권 QR 하나만 화면에 비춰 주세요.'
                      : '입장할 한 명의 입장권 QR을 비춰 주세요.',
                  textAlign: TextAlign.center,
                  style: context.textStyles.body1Medium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
