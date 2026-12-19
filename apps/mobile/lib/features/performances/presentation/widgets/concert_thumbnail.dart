import 'package:flutter/widgets.dart';

// 원본 비율을 유지하고 긴 변의 디코딩 해상도를 제한한다. 사진이 잘리는
// BoxFit.cover와 세로로 긴 포스터를 고려해 표시 폭의 두 배까지 허용한다.
ImageProvider? concertPosterThumbnail(BuildContext context, String? url) =>
    _thumbnail(context, url, maxExtent: 200);

// 참여 팀(48)과 라인업(35)은 같은 사진의 디코딩 결과를 공유한다.
ImageProvider? concertBandThumbnail(BuildContext context, String? url) =>
    _thumbnail(context, url, maxExtent: 96);

ImageProvider? _thumbnail(
  BuildContext context,
  String? url, {
  required int maxExtent,
}) {
  if (url == null || url.trim().isEmpty) return null;
  final pixels = (maxExtent * MediaQuery.devicePixelRatioOf(context)).ceil();
  return ResizeImage(
    NetworkImage(url),
    width: pixels,
    height: pixels,
    policy: ResizeImagePolicy.fit,
  );
}
