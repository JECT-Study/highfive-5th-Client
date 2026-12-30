import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../models/concert_detail.dart';

/// 공연 정보 불러오기 시트에서 고른 것.
enum RecruitPostLoadChoice {
  /// 네, 불러올게요 → 공고 작성 화면.
  load,

  /// 아니요, 수정할게요 → 공연 정보 수정 화면. 수정 후 다시 "모집 공고 올리기"를 눌러야 작성한다.
  edit,
}

/// "공연 페이지 정보를 불러올까요?" 시트 (Figma `공연 정보 불러오기` 1372:4560).
/// 공연 상세에 이미 있는 값만 보인다. 그냥 닫으면 null.
Future<RecruitPostLoadChoice?> showRecruitPostLoadSheet(
  BuildContext context, {
  required ConcertDetail concert,
  bool Function(WidgetRef)? canShow,
}) => showAppBottomSheet<RecruitPostLoadChoice>(
  context,
  scrollable: true,
  builder: (_) {
    final sheet = RecruitPostLoadSheet(concert: concert);
    if (canShow == null) return sheet;
    return Consumer(
      child: sheet,
      builder: (context, ref, child) {
        if (canShow(ref)) return child!;
        final route = ModalRoute.of(context)!;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (route.isActive) route.navigator?.removeRoute(route);
        });
        return const SizedBox.shrink();
      },
    );
  },
);

class RecruitPostLoadSheet extends StatelessWidget {
  const RecruitPostLoadSheet({super.key, required this.concert});

  final ConcertDetail concert;

  static const loadKey = ValueKey('recruitPostLoad_load');
  static const editKey = ValueKey('recruitPostLoad_edit');

  /// Figma: 정해지지 않은 값.
  static const _undecided = '미정';

  @override
  Widget build(BuildContext context) {
    final genres = concert.genreLabels;
    final fee = concert.rentalFee;
    void choose(RecruitPostLoadChoice choice) =>
        Navigator.of(context).pop(choice);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        const Padding(
          // Figma: 손잡이와 제목 사이 4를 더 띄운다.
          padding: EdgeInsets.only(top: AppSpacing.x1),
          child: AppModalHeader(
            title: '공연 페이지 정보를 불러올까요?',
            subtitle: '아래 정보가 공고에 미리 채워져요.\n불러온 뒤에도 공고에서 수정할 수 있어요.',
          ),
        ),
        QrListCard(
          rows: [
            (label: '공연제목', value: concert.title),
            (
              label: '날짜',
              value: formatLocalDate(concert.performDate) ?? _undecided,
            ),
            (
              label: '장르',
              value: genres.isEmpty ? _undecided : genres.join(' / '),
            ),
            (label: '장소', value: concert.place ?? _undecided),
            (
              label: '대관비',
              value: fee == null
                  ? _undecided
                  : '${fee.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (match) => '${match[1]},')}원',
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, bounds) {
            final edit = AppButton(
              key: editKey,
              label: '아니요, 수정할게요',
              horizontalPadding: AppSpacing.x2,
              variant: AppButtonVariant.weak,
              onPressed: () => choose(RecruitPostLoadChoice.edit),
            );
            final load = AppButton(
              key: loadKey,
              label: '네, 불러올게요',
              horizontalPadding: AppSpacing.x2,
              onPressed: () => choose(RecruitPostLoadChoice.load),
            );
            if (bounds.maxWidth < MediaQuery.textScalerOf(context).scale(320)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x2,
                children: [edit, load],
              );
            }
            return Row(
              spacing: AppSpacing.x2,
              children: [
                Expanded(child: edit),
                Expanded(child: load),
              ],
            );
          },
        ),
      ],
    );
  }
}
