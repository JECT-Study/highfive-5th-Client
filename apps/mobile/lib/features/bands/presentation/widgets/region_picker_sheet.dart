import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../models/band_options.dart';

/// 활동 지역(시·도)을 하나 고르는 시트. 고른 코드를 돌려주고, 그냥 닫으면 null.
/// 목록은 서버 `REGION` 순서로 표시한다. 시·군·구는 이 시트를 닫은 뒤 선택한다.
Future<String?> showRegionPickerSheet(
  BuildContext context, {
  required List<BandOption> regions,
  required String? selectedCode,
}) => showAppBottomSheet<String>(
  context,
  scrollable: true,
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AppModalHeader(title: '활동 지역'),
      for (final region in regions)
        AppListRow(
          key: ValueKey('region_${region.code}'),
          title: region.label,
          trailing: region.code == selectedCode
              ? AppIcon(AppIcons.check, color: context.colors.labelNormal)
              : null,
          onTap: () => Navigator.of(context).pop(region.code),
        ),
    ],
  ),
);
