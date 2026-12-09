import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';

/// DEV 갤러리에서 공연장 지도의 네이티브 SDK 연결을 확인한다.
class ConcertVenueMapPreview extends StatefulWidget {
  const ConcertVenueMapPreview({
    super.key,
    required this.nativeAppKey,
    required this.onBack,
  });

  final String nativeAppKey;
  final VoidCallback onBack;

  @override
  State<ConcertVenueMapPreview> createState() => _ConcertVenueMapPreviewState();
}

class _ConcertVenueMapPreviewState extends State<ConcertVenueMapPreview> {
  // 앱 프로세스의 flavor는 고정이다. 동시에 열거나 재진입해도 초기화는 공유한다.
  static Future<void>? _sdkInitialization;

  int _attempt = 0;
  bool _initialized = false;
  bool _ready = false;
  String? _mapError;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeSdk());
  }

  Future<void> _initializeSdk() async {
    final attempt = ++_attempt;
    final future = _sdkInitialization ??= KakaoMapSdk.instance.initialize(
      widget.nativeAppKey,
    );
    try {
      await future;
    } catch (_) {
      if (identical(_sdkInitialization, future)) _sdkInitialization = null;
      if (mounted && attempt == _attempt) {
        setState(() => _mapError = '카카오맵을 시작하지 못했어요. 다시 시도해 주세요.');
      }
      return;
    }
    if (mounted && attempt == _attempt) setState(() => _initialized = true);
  }

  void _retry() {
    if (_mapError == null) return;
    setState(() {
      _ready = false;
      _initialized = false;
      _mapError = null;
    });
    unawaited(_initializeSdk());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: '공연장 지도',
        leading: AppIconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          tooltip: '뒤로',
          onPressed: widget.onBack,
        ),
      ),
      body: SafeArea(child: _buildMap()),
    );
  }

  Widget _buildMap() {
    if (_mapError case final message?) {
      return ErrorView(
        message: message,
        actionLabel: '다시 시도',
        onAction: _retry,
      );
    }
    if (!_initialized) return const LoadingView();
    final attempt = _attempt;
    return Stack(
      fit: StackFit.expand,
      children: [
        KakaoMap(
          // 사용자 위치와 무관하게 홍대 공연장 일대에서 시작한다.
          option: const KakaoMapOption(position: LatLng(37.551, 126.919)),
          onMapReady: (_) {
            if (mounted && attempt == _attempt && !_ready) {
              setState(() => _ready = true);
            }
          },
          onMapError: (error) {
            if (!mounted || attempt != _attempt) return;
            setState(() {
              _mapError = switch (error) {
                KakaoAuthError(code: 401 || 403) =>
                  '지도 인증에 실패했어요. 카카오맵 사용 설정과 앱 등록 정보를 확인해 주세요.',
                _ => '지도를 불러오지 못했어요. 연결을 확인한 뒤 다시 시도해 주세요.',
              };
            });
          },
        ),
        if (!_ready) const LoadingView(),
      ],
    );
  }
}
