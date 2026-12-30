import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/sdk/link_opener.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/term_document.dart';
import 'term_document_load.dart';

/// 약관 본문 화면 (Figma `1965:11556`). 서버가 준 `contentUrl` 페이지를 WebView로 보여 준다.
/// [url]이 없으면 [body]를 보인다 (불러오는 중·오류·본문 없음).
///
/// 스크립트는 등록된 노션 약관([TermDocument])에서만 켠다.
/// 본문을 못 열면 다시 시도하거나, 사용자가 눌렀을 때만 브라우저로 연다.
class TermWebPage extends StatefulWidget {
  const TermWebPage({super.key, this.title, this.url, this.body});

  final String? title;
  final String? url;
  final Widget? body;

  @override
  State<TermWebPage> createState() => _TermWebPageState();
}

class _TermWebPageState extends State<TermWebPage> {
  /// 브라우저가 이 안에 응답하지 않으면 열지 못한 것으로 본다.
  static const _openTimeout = Duration(seconds: 10);

  TermDocument? _document;

  /// 지금 화면의 본문 요청. 다시 시도하거나 문서가 바뀌면 새로 만든다.
  TermDocumentLoad? _load;
  bool _opening = false;
  bool _openFailed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(TermWebPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _start();
  }

  @override
  void dispose() {
    _load?.cancel();
    super.dispose();
  }

  void _start() {
    _load?.cancel();
    _opening = false;
    _openFailed = false;
    final document = _document = switch (widget.url) {
      final url? => TermDocument.parse(url),
      null => null,
    };
    _load = document == null
        ? null
        : TermDocumentLoad(document, onChanged: () => setState(() {}));
  }

  Future<void> _openBrowser(TermDocument document) async {
    if (_opening) return;
    final load = _load;
    setState(() {
      _opening = true;
      _openFailed = false;
    });
    var opened = false;
    try {
      opened = await const LinkOpener()
          .openWeb(document.uri.toString())
          .timeout(_openTimeout);
    } on Exception {
      opened = false;
    }
    // 여는 사이 다시 시도했거나 다른 문서로 바뀌었으면 이 결과는 버린다.
    if (!mounted || load != _load) return;
    setState(() {
      _opening = false;
      _openFailed = !opened;
    });
  }

  @override
  Widget build(BuildContext context) {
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
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (widget.url == null) return widget.body ?? const SizedBox.shrink();
    final document = _document;
    final load = _load;
    if (document == null || load == null) {
      return const EmptyView(message: '약관을 열 수 없어요.\n나중에 다시 확인해 주세요.');
    }
    final view = load.view;
    return switch (load.status) {
      TermLoadStatus.failed => _failure(document),
      TermLoadStatus.loading => Stack(children: [?view, const LoadingView()]),
      TermLoadStatus.ready => view ?? _failure(document),
    };
  }

  Widget _failure(TermDocument document) {
    void openBrowser() => _openBrowser(document);
    if (document.mode == TermDocumentMode.browserOnly) {
      return _ScrollableCenter(
        child: ErrorView(
          message: _openFailed ? '브라우저를 열지 못했어요.' : '앱에서 볼 수 없는 약관이에요.',
          actionLabel: '브라우저로 열기',
          loading: _opening,
          onAction: openBrowser,
        ),
      );
    }
    return _ScrollableCenter(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ErrorView(
            message: _openFailed ? '브라우저를 열지 못했어요.' : '약관을 불러오지 못했어요.',
            actionLabel: '다시 시도',
            onAction: () => setState(_start),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              0,
              AppSpacing.x5,
              AppSpacing.x5,
            ),
            child: AppButton(
              label: '브라우저로 열기',
              variant: AppButtonVariant.weak,
              loading: _opening,
              onPressed: openBrowser,
            ),
          ),
        ],
      ),
    );
  }
}

/// 가운데에 두되, 낮은 화면에서는 넘치지 않고 스크롤한다.
class _ScrollableCenter extends StatelessWidget {
  const _ScrollableCenter({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: constraints.maxWidth,
          minHeight: constraints.maxHeight,
        ),
        child: Center(child: child),
      ),
    ),
  );
}
