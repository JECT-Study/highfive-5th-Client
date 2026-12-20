import 'package:flutter/widgets.dart';

/// 큰 원본은 그리는 크기에 맞춰 디코딩한다.
///
/// 세로 포스터가 `BoxFit.cover`로 잘리는 경우를 고려해 [extent]의 두 배까지 허용하고,
/// 원본보다 키우지 않는다. 네트워크 사진이 아니거나 이미 크기를 정한 `ResizeImage`는
/// 다시 감싸면 assert가 나므로 그대로 돌려준다.
ImageProvider thumbnailImage(
  BuildContext context,
  ImageProvider source,
  double extent,
) {
  if (source is! NetworkImage) return source;
  final pixels = (extent * 2 * MediaQuery.devicePixelRatioOf(context)).ceil();
  return ResizeImage(
    source,
    width: pixels,
    height: pixels,
    policy: ResizeImagePolicy.fit,
  );
}
