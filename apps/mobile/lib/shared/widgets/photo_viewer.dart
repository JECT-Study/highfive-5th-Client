import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'app_icon.dart';
import 'app_top_bar.dart';
import 'loading_view.dart';
import 'thumbnail_image.dart';

/// 누르면 사진을 크게 띄우는 영역. [photos]가 비어 있으면 [child]를 그대로 둔다.
/// 카드 안에 두면 사진을 누를 때 카드의 이동 대신 사진이 열린다.
class ZoomablePhoto extends StatelessWidget {
  const ZoomablePhoto({
    super.key,
    required this.photos,
    this.index = 0,
    required this.child,
  });

  /// 줄이지 않은 원본. 여러 장이면 크게 띄운 채 옆으로 넘긴다.
  final List<ImageProvider> photos;

  /// 이 영역이 보여 주는 사진의 순서.
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return child;
    return Semantics(
      container: true,
      button: true,
      label: '사진 크게 보기',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showPhotoViewer(context, photos: photos, index: index),
        child: child,
      ),
    );
  }
}

/// 사진을 잘리지 않게 화면 가득 띄운다. 두 손가락으로 확대하고, 닫기 버튼이나 뒤로 가기로 닫는다.
Future<void> showPhotoViewer(
  BuildContext context, {
  required List<ImageProvider> photos,
  int index = 0,
}) => showDialog<void>(
  context: context,
  useSafeArea: false,
  // 어느 화면에서 열어도 사진 뒤는 어둡고 닫기 버튼은 밝게 보인다.
  builder: (_) => Theme(
    data: AppTheme.concertDark,
    child: PhotoViewer(photos: photos, initialIndex: index),
  ),
);

/// 크게 띄운 사진 화면. 보통 [showPhotoViewer]로 띄운다.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.photos, this.initialIndex = 0});

  final List<ImageProvider> photos;
  final int initialIndex;

  static const closeKey = ValueKey('photoViewer_close');

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.photos.length;
    return Scaffold(
      backgroundColor: context.colors.staticBlack,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x2),
              child: Row(
                children: [
                  AppIconButton(
                    key: PhotoViewer.closeKey,
                    icon: const AppIcon(AppIcons.close),
                    tooltip: '닫기',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: count < 2
                        ? const SizedBox()
                        : Text(
                            '${_index + 1} / $count',
                            textAlign: TextAlign.center,
                            style: context.textStyles.body1Medium.copyWith(
                              color: context.colors.labelNormal,
                            ),
                          ),
                  ),
                  const SizedBox(width: AppIconButton.extent),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                // 확대한 사진을 옆으로 밀 때 다음 장으로 넘어가지 않게 한다.
                physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                itemCount: count,
                onPageChanged: (index) => setState(() {
                  _index = index;
                  _zoomed = false;
                }),
                itemBuilder: (context, index) => _ZoomArea(
                  photo: widget.photos[index],
                  onZoomChanged: (zoomed) {
                    if (index == _index && zoomed != _zoomed) {
                      setState(() => _zoomed = zoomed);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomArea extends StatefulWidget {
  const _ZoomArea({required this.photo, required this.onZoomChanged});

  final ImageProvider photo;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomArea> createState() => _ZoomAreaState();
}

class _ZoomAreaState extends State<_ZoomArea> {
  static const _maxScale = 4.0;

  final _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: _transform,
    maxScale: _maxScale,
    onInteractionEnd: (_) =>
        widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1),
    child: SizedBox.expand(
      child: Image(
        // 확대해도 선명하도록 화면의 긴 변보다 크게, 원본보다 크지 않게 읽는다.
        image: thumbnailImage(
          context,
          widget.photo,
          MediaQuery.sizeOf(context).longestSide,
        ),
        fit: BoxFit.contain,
        semanticLabel: '사진',
        frameBuilder: (_, child, frame, loaded) =>
            loaded || frame != null ? child : const LoadingView(),
        errorBuilder: (context, _, _) => Center(
          child: Text(
            '사진을 불러오지 못했어요. 닫은 뒤 다시 열어 주세요.',
            textAlign: TextAlign.center,
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelNeutral,
            ),
          ),
        ),
      ),
    ),
  );
}
