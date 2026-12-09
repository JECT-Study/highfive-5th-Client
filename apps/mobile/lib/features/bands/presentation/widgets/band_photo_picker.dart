import 'package:flutter/material.dart';

import '../../../../core/sdk/app_settings.dart';
import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../auth/models/photo_pick_problem.dart';

/// 밴드 사진(대표 사진·사진 목록)을 앨범·카메라 중 어디서 가져올지 묻는다. 닫으면 null.
/// 문구와 순서는 개인 프로필 사진 화면과 같다.
Future<PhotoSource?> pickBandPhotoSource(BuildContext context) =>
    showAppBottomSheet<PhotoSource>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppListRow(
            key: bandPhotoAlbumKey,
            title: '앨범에서 선택',
            onTap: () => Navigator.of(context).pop(PhotoSource.album),
          ),
          AppListRow(
            key: bandPhotoCameraKey,
            title: '사진 찍기',
            onTap: () => Navigator.of(context).pop(PhotoSource.camera),
          ),
        ],
      ),
    );

const bandPhotoAlbumKey = ValueKey('band_photo_album');
const bandPhotoCameraKey = ValueKey('band_photo_camera');

/// 사진을 고르지 못한 이유를 알린다. 용량·형식이면 [retry]로 다시 고르게 하고, 권한이면 설정으로 보낸다.
Future<void> showBandPhotoProblem(
  BuildContext context,
  PhotoPickProblem problem, {
  required Future<void> Function() retry,
}) async {
  switch (problem) {
    case PhotoPickProblem.tooLarge || PhotoPickProblem.unsupportedType:
      final again = await showAppDialog(
        context,
        title: '사진을 올릴 수 없어요',
        message: problem == PhotoPickProblem.tooLarge
            ? '사진은 10MB까지 올릴 수 있어요'
            : 'jpg, png, heic 사진만 올릴 수 있어요',
        confirmLabel: '다시 고르기',
        cancelLabel: '닫기',
      );
      if (again) await retry();
    case PhotoPickProblem.cameraDenied || PhotoPickProblem.albumDenied:
      final camera = problem == PhotoPickProblem.cameraDenied;
      final openSettings = await showAppDialog(
        context,
        title: camera ? '카메라 권한이 필요해요' : '사진 접근 권한이 필요해요',
        message: camera ? '설정에서 카메라 접근을 허용해 주세요.' : '설정에서 사진 접근을 허용해 주세요.',
        confirmLabel: '설정 열기',
        cancelLabel: '닫기',
      );
      if (openSettings) await openAppSettings();
    case PhotoPickProblem.unknown:
      await showAppDialog(
        context,
        title: '사진을 불러오지 못했어요',
        message: '잠시 후 다시 시도해 주세요.',
        confirmLabel: '확인',
      );
  }
}
