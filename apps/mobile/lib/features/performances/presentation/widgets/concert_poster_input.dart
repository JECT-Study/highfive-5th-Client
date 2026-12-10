import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/show/image_input.dart';
import '../../models/concert_poster_rules.dart';
import '../providers/concert_poster_picker_provider.dart';

/// 유효하고 기기에서 열 수 있는 사진만 폼에 전달한다.
class ConcertPosterInput extends ConsumerStatefulWidget {
  const ConcertPosterInput({
    super.key,
    this.existingUrl,
    this.photo,
    this.previewOnly = false,
    required this.onSelected,
    required this.enabled,
  });

  final String? existingUrl;
  final PickedPhoto? photo;
  final bool previewOnly;
  final ValueChanged<PickedPhoto> onSelected;
  final bool enabled;

  @override
  ConsumerState<ConcertPosterInput> createState() => _ConcertPosterInputState();
}

class _ConcertPosterInputState extends ConsumerState<ConcertPosterInput> {
  bool _picking = false;

  Future<void> _pick() async {
    if (_picking || !widget.enabled) return;
    setState(() => _picking = true);
    try {
      final picked = await ref
          .read(concertPosterPickerProvider)
          .pick(PhotoSource.album);
      if (picked == null || !mounted || !widget.enabled) return;

      final issue = validateConcertPoster(picked.sizeBytes, picked.contentType);
      if (issue != null) {
        showAppToast(context, switch (issue) {
          ConcertPosterIssue.empty => '빈 파일이에요. 다른 사진을 선택해 주세요.',
          ConcertPosterIssue.tooLarge => '10MB 이하의 사진을 선택해 주세요.',
          ConcertPosterIssue.unsupported => 'JPG, PNG, HEIC 사진을 선택해 주세요.',
        });
        return;
      }
      final image = FileImage(File(picked.path));
      var failed = false;
      await precacheImage(image, context, onError: (_, _) => failed = true);
      if (!mounted || !widget.enabled) return;
      if (failed) {
        showAppToast(context, '사진을 열 수 없어요. 다른 사진을 선택해 주세요.');
      } else {
        widget.onSelected(picked);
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
      helperText: widget.previewOnly
          ? '예시 공연에서는 선택한 사진을 미리 볼 수 있어요.'
          : 'JPG, PNG, HEIC 사진을 10MB까지 올릴 수 있어요.',
      image: switch (widget.photo) {
        final picked? => FileImage(File(picked.path)),
        null when existingUrl != null && existingUrl.isNotEmpty => NetworkImage(
          existingUrl,
        ),
        _ => null,
      },
      onTap: widget.enabled && !_picking ? _pick : null,
    );
  }
}
