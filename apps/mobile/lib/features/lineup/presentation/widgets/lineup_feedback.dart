import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/error_view.dart';

/// 불러오지 못했다. 안내 문구와 "다시 시도" (약관 시트의 실패 모양과 같다).
class LineupLoadFailure extends StatelessWidget {
  const LineupLoadFailure({
    super.key,
    required this.title,
    required this.message,
    required this.retryKey,
    required this.onRetry,
  });

  /// 예: 셋리스트를 불러오지 못했어요.
  final String title;

  /// 서버 안내나 공통 안내 (`failureMessage`).
  final String message;
  final Key retryKey;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ErrorView(
      message: '$title\n$message',
      actionLabel: '다시 시도',
      actionKey: retryKey,
      onAction: onRetry,
    );
  }
}

/// 직접 입력한 곡을 넣었을 때 목록 아래에 보이는 안내 (Figma 셋리스트 편집 알림: 왼쪽 정렬, 아이콘·동작 없음).
/// 제목이 길면 줄을 바꿔 모두 보인다.
class LineupAddedNotice extends StatelessWidget {
  const LineupAddedNotice({super.key, required this.title});

  final String title;

  static const _minHeight = 40.0;

  /// 한글로 끝나면 받침에 따라 을/를, 그 밖의 글자는 를로 붙인다.
  static String message(String title) {
    final last = title.runes.isEmpty ? 0 : title.runes.last;
    final hasFinalConsonant =
        last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 != 0;
    return "'$title'${hasFinalConsonant ? '을' : '를'} 추가했어요";
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x3,
          vertical: AppSpacing.x2,
        ),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: colors.primaryTintSurface,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          message(title),
          textAlign: TextAlign.start,
          style: context.textStyles.body1Medium.copyWith(
            color: colors.statusPositive,
          ),
        ),
      ),
    );
  }
}

/// 저장 실패처럼 화면을 바꾸지 않는 짧은 안내.
/// 토스트 시안이 없어 토스트용 의미 색(inverse)으로 아래에 잠깐 띄운다.
void showLineupToast(BuildContext context, String message) {
  final colors = context.colors;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: context.textStyles.body1Regular.copyWith(
            color: colors.inverseLabel,
          ),
        ),
        backgroundColor: colors.inverseBackground,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
}
