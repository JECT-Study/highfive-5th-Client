import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/concert_venue.dart';
import 'venue_map_playback.dart';

/// 공연장 위치에 네이티브 지도 핀을 고정한다. 기기 위치 권한은 쓰지 않는다.
class ConcertVenueMap extends StatelessWidget {
  const ConcertVenueMap({
    super.key,
    required this.nativeAppKey,
    required ConcertVenue this.venue,
    this.embedded = false,
  });

  /// DEV 갤러리는 홍대 일대의 지도 연결 상태만 보여준다.
  const ConcertVenueMap.preview({super.key, required this.nativeAppKey})
    : venue = null,
      embedded = false;

  static const expandKey = ValueKey('concertVenueMap_expand');
  static const closeKey = ValueKey('concertVenueMap_close');

  final String nativeAppKey;
  final ConcertVenue? venue;

  /// 스크롤 화면 안의 지도(정보 탭, 티켓 미리보기). 세로 입력을 부모에 넘기고
  /// iOS에서는 스크롤 중이거나 가려진 동안 렌더링을 쉰다. 누르면 움직일 수 있는 큰 지도를 띄운다.
  final bool embedded;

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
    final coordinates = venue.coordinates;
    if (coordinates == null) {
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
    final position = LatLng(coordinates.latitude, coordinates.longitude);
    return _NativeMap(
      key: ValueKey((position, embedded)),
      nativeAppKey: nativeAppKey,
      position: position,
      showPin: true,
      embedded: embedded,
      onTap: embedded
          ? () => showDialog<void>(
              context: context,
              useSafeArea: false,
              builder: (_) =>
                  _FullVenueMap(nativeAppKey: nativeAppKey, venue: venue),
            )
          : null,
    );
  }
}

/// 화면 가득 띄운 지도. 밀어서 옮기고 두 손가락으로 확대한다.
class _FullVenueMap extends StatelessWidget {
  const _FullVenueMap({required this.nativeAppKey, required this.venue});

  final String nativeAppKey;
  final ConcertVenue venue;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.backgroundNormal,
    appBar: AppTopBar(
      title: venue.name.trim().isEmpty ? '공연 장소' : venue.name,
      leading: AppIconButton(
        key: ConcertVenueMap.closeKey,
        icon: const AppIcon(AppIcons.close),
        tooltip: '닫기',
        onPressed: () => Navigator.of(context).pop(),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ConcertVenueMap(nativeAppKey: nativeAppKey, venue: venue),
          ),
          if (venue.address.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.x5),
              child: Text(
                venue.address,
                style: context.textStyles.body1Regular.copyWith(
                  color: context.colors.labelNeutral,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _NativeMap extends StatefulWidget {
  const _NativeMap({
    super.key,
    required this.nativeAppKey,
    required this.position,
    required this.showPin,
    this.embedded = false,
    this.onTap,
  });

  final String nativeAppKey;
  final LatLng position;
  final bool showPin;
  final bool embedded;
  final VoidCallback? onTap;

  @override
  State<_NativeMap> createState() => _NativeMapState();
}

class _NativeMapState extends State<_NativeMap> {
  // 같은 앱 키로 열린 지도 화면은 SDK 초기화를 공유한다.
  static ({String appKey, Future<void> ready})? _sdk;
  int _attempt = 0;
  KakaoMap? _map;
  VenueMapPlayback? _playback;
  bool _ready = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 티켓 탭으로 바로 들어오면 정보 탭은 숨은 채 만들어진다. 지도 엔진은 처음 보일 때 띄운다.
    if (_attempt == 0 && TickerMode.valuesOf(context).enabled) {
      unawaited(_initializeSdk());
    }
  }

  @override
  void didUpdateWidget(_NativeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_attempt > 0 && widget.nativeAppKey != oldWidget.nativeAppKey) {
      _restart();
    }
  }

  @override
  void dispose() {
    _playback?.dispose();
    super.dispose();
  }

  Future<void> _initializeSdk() async {
    final attempt = ++_attempt;
    final appKey = widget.nativeAppKey;
    var sdk = _sdk;
    if (sdk == null || sdk.appKey != appKey) {
      sdk = (appKey: appKey, ready: KakaoMapSdk.instance.initialize(appKey));
      _sdk = sdk;
    }
    try {
      await sdk.ready;
    } catch (_) {
      if (identical(_sdk?.ready, sdk.ready)) _sdk = null;
      _fail(attempt, '카카오맵을 시작하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (!mounted || attempt != _attempt) return;
    // 부모가 새로고침되거나 핀이 준비돼도 같은 플랫폼 뷰의 생성 옵션을 다시 만들지 않는다.
    setState(() {
      if (widget.embedded &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.iOS) {
        _playback = VenueMapPlayback(
          onResumeFailed: () =>
              _fail(attempt, '지도를 불러오지 못했어요. 연결을 확인한 뒤 다시 시도해 주세요.'),
        );
      }
      _map = KakaoMap(
        forceGesture: !widget.embedded,
        option: KakaoMapOption(position: widget.position),
        onMapLifecycle: _playback,
        onMapReady: (controller) => unawaited(_onMapReady(controller, attempt)),
        onMapError: (error) => _fail(attempt, switch (error) {
          KakaoAuthError(code: 401 || 403) =>
            '지도 인증에 실패했어요. 카카오맵 사용 설정과 앱 등록 정보를 확인해 주세요.',
          _ => '지도를 불러오지 못했어요. 연결을 확인한 뒤 다시 시도해 주세요.',
        }),
      );
    });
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
      _playback?.ready(controller);
      setState(() => _ready = true);
    }
  }

  void _fail(int attempt, String message) {
    if (!mounted || attempt != _attempt || _error != null) return;
    _playback?.dispose();
    _playback = null;
    setState(() => _error = message);
  }

  void _restart() {
    _playback?.dispose();
    _playback = null;
    _ready = false;
    _map = null;
    _error = null;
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
            onAction: () {
              if (_error != null) setState(_restart);
            },
          ),
        ),
      );
    }
    final map = _map;
    if (map == null) return const LoadingView();
    _playback?.bind(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        map,
        if (!_ready)
          const LoadingView()
        else if (widget.onTap case final onTap?)
          // 네이티브 지도가 탭을 가져가지 않게 위에서 받는다. 세로 드래그는 부모가 스크롤한다.
          Semantics(
            button: true,
            label: '지도 크게 보기',
            child: GestureDetector(
              key: ConcertVenueMap.expandKey,
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
            ),
          ),
      ],
    );
  }
}
