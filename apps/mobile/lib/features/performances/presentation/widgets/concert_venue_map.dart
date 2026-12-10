import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/concert_venue.dart';

/// 검색에서 받은 위치에 네이티브 지도 핀을 고정한다. 기기 위치 권한은 쓰지 않는다.
class ConcertVenueMap extends StatelessWidget {
  const ConcertVenueMap({
    super.key,
    required this.nativeAppKey,
    required ConcertVenue this.venue,
  });

  /// DEV 갤러리는 홍대 일대의 지도 연결 상태만 보여준다.
  const ConcertVenueMap.preview({super.key, required this.nativeAppKey})
    : venue = null;

  final String nativeAppKey;
  final ConcertVenue? venue;

  @override
  Widget build(BuildContext context) {
    final venue = this.venue;
    if (venue == null) {
      return _NativeMap(
        nativeAppKey: nativeAppKey,
        position: const LatLng(37.551, 126.919),
        showPin: false,
      );
    }
    final lat = venue.latitude;
    final lng = venue.longitude;
    if (lat == null ||
        !lat.isFinite ||
        lat.abs() > 90 ||
        lng == null ||
        !lng.isFinite ||
        lng.abs() > 180) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Text(
            '지도에 표시할 위치가 없어요. 아래 장소명과 주소를 확인해 주세요.',
            textAlign: TextAlign.center,
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelNeutral,
            ),
          ),
        ),
      );
    }
    final position = LatLng(lat, lng);
    return _NativeMap(
      key: ValueKey(position),
      nativeAppKey: nativeAppKey,
      position: position,
      showPin: true,
    );
  }
}

class _NativeMap extends StatefulWidget {
  const _NativeMap({
    super.key,
    required this.nativeAppKey,
    required this.position,
    required this.showPin,
  });

  final String nativeAppKey;
  final LatLng position;
  final bool showPin;

  @override
  State<_NativeMap> createState() => _NativeMapState();
}

class _NativeMapState extends State<_NativeMap> {
  // 앱 프로세스의 flavor는 고정이다. 두 지도 화면이 SDK 초기화를 공유한다.
  static Future<void>? _sdkInitialization;
  int _attempt = 0;
  bool _initialized = false;
  bool _ready = false;
  String? _error;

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
      _fail(attempt, '카카오맵을 시작하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (mounted && attempt == _attempt) setState(() => _initialized = true);
  }

  Future<void> _onMapReady(KakaoMapController controller, int attempt) async {
    if (!mounted || attempt != _attempt || _error != null) return;
    if (widget.showPin) {
      try {
        // iOS 지도는 POI 비트맵을 @2x 기준으로 해석한다.
        final scale = defaultTargetPlatform == TargetPlatform.iOS
            ? 2 / MediaQuery.devicePixelRatioOf(context)
            : 1.0;
        await controller.labelLayer.addPoi(
          widget.position,
          style: PoiStyle(
            // Android 플러그인이 비트맵을 만들 때 이미 기기 밀도를 적용한다.
            applyDpScale: false,
            icon: KImage.fromAsset(
              'assets/icons/venue_marker.png',
              (40 * scale).round(),
              (46 * scale).round(),
            ),
          ),
        );
      } catch (_) {
        _fail(attempt, '지도에 공연장 위치를 표시하지 못했어요. 다시 시도해 주세요.');
        return;
      }
    }
    if (mounted && attempt == _attempt && _error == null && !_ready) {
      setState(() => _ready = true);
    }
  }

  void _fail(int attempt, String message) {
    if (mounted && attempt == _attempt) setState(() => _error = message);
  }

  void _retry() {
    if (_error == null) return;
    setState(() {
      _ready = false;
      _initialized = false;
      _error = null;
    });
    unawaited(_initializeSdk());
  }

  @override
  Widget build(BuildContext context) {
    if (_error case final message?) {
      return Center(
        child: SingleChildScrollView(
          child: ErrorView(
            message: message,
            actionLabel: '다시 시도',
            onAction: _retry,
          ),
        ),
      );
    }
    if (!_initialized) return const LoadingView();
    final attempt = _attempt;
    return Stack(
      fit: StackFit.expand,
      children: [
        KakaoMap(
          option: KakaoMapOption(position: widget.position),
          onMapReady: (controller) =>
              unawaited(_onMapReady(controller, attempt)),
          onMapError: (error) => _fail(attempt, switch (error) {
            KakaoAuthError(code: 401 || 403) =>
              '지도 인증에 실패했어요. 카카오맵 사용 설정과 앱 등록 정보를 확인해 주세요.',
            _ => '지도를 불러오지 못했어요. 연결을 확인한 뒤 다시 시도해 주세요.',
          }),
        ),
        if (!_ready) const LoadingView(),
      ],
    );
  }
}
