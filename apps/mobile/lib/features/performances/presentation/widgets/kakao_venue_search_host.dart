import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/concert_venue.dart';
import '../providers/kakao_venue_search_provider.dart';

/// 네이티브 WebView는 키워드 검색용으로만 사용하고 결과는 Flutter에서 그린다.
class KakaoVenueSearchHost extends ConsumerStatefulWidget {
  const KakaoVenueSearchHost({
    super.key,
    required this.javascriptAppKey,
    required this.builder,
  });

  final String javascriptAppKey;
  final Widget Function(BuildContext context, VenueSearch search) builder;

  @override
  ConsumerState<KakaoVenueSearchHost> createState() =>
      _KakaoVenueSearchHostState();
}

class _KakaoVenueSearchHostState extends ConsumerState<KakaoVenueSearchHost> {
  late final _session = ref.read(kakaoVenueSearchFactoryProvider)(
    widget.javascriptAppKey,
  );

  late final _search = createVenueSearch(_session);

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          width: 1,
          height: 1,
          child: ValueListenableBuilder<WebViewController?>(
            valueListenable: _session.controller,
            builder: (context, controller, _) => controller == null
                ? const SizedBox.shrink()
                : ExcludeSemantics(
                    child: IgnorePointer(
                      child: WebViewWidget(
                        key: ObjectKey(controller),
                        controller: controller,
                      ),
                    ),
                  ),
          ),
        ),
        widget.builder(context, _search),
      ],
    );
  }
}
