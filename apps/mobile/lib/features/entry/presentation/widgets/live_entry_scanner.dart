import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../models/live_entry.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/error_view.dart';
import 'live_entry_scan_surface.dart';

/// 사용자가 연 스캐너 한 번당 입장권 한 장만 전달한다.
class LiveEntryScanner extends StatefulWidget {
  const LiveEntryScanner({
    super.key,
    required this.onScan,
    required this.onClose,
    required this.status,
    this.concertInfo,
    this.notice,
    this.onSearch,
  });

  final ValueChanged<String> onScan;
  final VoidCallback onClose;
  final LiveEntryStatus status;
  final Widget? concertInfo;
  final Widget? notice;
  final VoidCallback? onSearch;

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

  void _leave(VoidCallback next) {
    if (_finished) return;
    setState(() => _finished = true);
    _releaseCamera();
    next();
  }

  Widget _error(bool denied) => ColoredBox(
    color: AppColors.concertDark.fillStrong,
    child: ErrorView(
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
    ),
  );

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return LiveEntryScanSurface(
      status: widget.status,
      concertInfo: widget.concertInfo,
      notice: widget.notice,
      invalid: _invalid,
      onClose: () => _leave(widget.onClose),
      onSearch: widget.onSearch == null ? null : () => _leave(widget.onSearch!),
      camera: _failed
          ? _error(false)
          : camera == null
          ? const SizedBox.expand()
          : LayoutBuilder(
              builder: (context, bounds) => MobileScanner(
                key: ObjectKey(camera),
                controller: camera,
                scanWindow: Offset.zero & bounds.biggest,
                onDetect: (capture) => _detect(camera, capture),
                onDetectError: (_, _) => _cameraFailed(camera),
                errorBuilder: (context, error) => _error(
                  error.errorCode == MobileScannerErrorCode.permissionDenied,
                ),
              ),
            ),
    );
  }
}
