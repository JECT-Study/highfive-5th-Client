import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/band_providers.dart';

/// 링크를 열지 못하는 환경에서도 기존 방 코드를 쓸 수 있도록 함께 보낸다.
Future<void> shareBandInvite(
  BuildContext context,
  WidgetRef ref, {
  required String name,
  required String? code,
}) async {
  if (code == null || code.isEmpty) return;
  final link = ref.read(bandInviteUriProvider)(code);
  final box = context.findRenderObject() as RenderBox?;
  final text = [
    "하이파이브에서 '$name' 밴드에 합류해 주세요!",
    if (link != null) link.toString(),
    '방 코드 $code',
  ].join('\n');
  await ref
      .read(shareSheetProvider)
      .shareText(
        text,
        origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
}
