import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/show/image_input.dart';
import '../providers/concert_poster_picker_provider.dart';

/// 고른 포스터는 이 폼의 미리보기로만 사용한다.
class ConcertPosterInput extends ConsumerStatefulWidget {
  const ConcertPosterInput({
    super.key,
    this.existingUrl,
    required this.enabled,
  });

  final String? existingUrl;
  final bool enabled;

  @override
  ConsumerState<ConcertPosterInput> createState() => _ConcertPosterInputState();
}

class _ConcertPosterInputState extends ConsumerState<ConcertPosterInput> {
  FileImage? _preview;
  bool _picking = false;

  Future<void> _pick() async {
    if (_picking || !widget.enabled) return;
    setState(() => _picking = true);
    try {
      final picked = await ref
          .read(concertPosterPickerProvider)
          .pick(PhotoSource.album);
      if (picked == null || !mounted || !widget.enabled) return;

      final image = FileImage(File(picked.path));
      var failed = false;
      await precacheImage(image, context, onError: (_, _) => failed = true);
      if (!mounted || !widget.enabled) return;
      if (failed) {
        showAppToast(context, '사진을 열 수 없어요. 다른 사진을 선택해 주세요.');
      } else {
        _preview = image;
      }
    } on PhotoAccessDenied {
      if (mounted && widget.enabled) {
        showAppToast(context, '기기 설정에서 사진 접근을 허용해 주세요.');
      }
    } on Exception {
      if (mounted && widget.enabled) {
        showAppToast(context, '앨범을 열지 못했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingUrl = widget.existingUrl;
    return ImageInput(
      title: '공연 포스터',
      placeholder: '앨범에서 포스터 선택',
      changeLabel: '사진 변경',
      helperText: '선택한 사진은 이 화면에서만 미리 볼 수 있어요. 공연에는 저장되지 않아요.',
      image:
          _preview ??
          (existingUrl == null || existingUrl.isEmpty
              ? null
              : NetworkImage(existingUrl)),
      onTap: widget.enabled && !_picking ? _pick : null,
    );
  }
}
