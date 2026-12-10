import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_top_bar.dart';
import '../widgets/concert_venue_map.dart';

/// DEV 갤러리에서 공연장 지도의 네이티브 SDK 연결을 확인한다.
class ConcertVenueMapPreview extends StatelessWidget {
  const ConcertVenueMapPreview({
    super.key,
    required this.nativeAppKey,
    required this.onBack,
  });

  final String nativeAppKey;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: '공연장 지도',
        leading: AppIconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          tooltip: '뒤로',
          onPressed: onBack,
        ),
      ),
      body: SafeArea(
        child: ConcertVenueMap.preview(nativeAppKey: nativeAppKey),
      ),
    );
  }
}
