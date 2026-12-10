import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/loading_view.dart';

/// 약관 본문 화면 (Figma `1965:11556`). 서버가 준 `contentUrl` 페이지를 WebView로 보여 준다.
/// [url]이 없으면 [body]를 보인다 (불러오는 중·오류·본문 없음).
class TermWebPage extends StatefulWidget {
  const TermWebPage({super.key, this.title, this.url, this.body});

  final String? title;
  final String? url;
  final Widget? body;

  @override
  State<TermWebPage> createState() => _TermWebPageState();
}

class _TermWebPageState extends State<TermWebPage> {
  WebViewController? _controller;

  /// 페이지를 다 받기 전까지 가운데에 로딩을 보인다.
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load(widget.url);
  }

  @override
  void didUpdateWidget(TermWebPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _load(widget.url);
  }

  void _load(String? url) {
    _loading = true;
    if (url == null) {
      _controller = null;
      return;
    }
    _controller = WebViewController()
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(url));
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: widget.title,
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: controller == null
            ? (widget.body ?? const SizedBox.shrink())
            : Stack(
                children: [
                  WebViewWidget(controller: controller),
                  if (_loading) const LoadingView(),
                ],
              ),
      ),
    );
  }
}
