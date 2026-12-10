import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_typography.dart';
import '../view_models/lineup_view_models.dart';
import 'lineup_formats.dart';

/// 공연 정보에서 사용자가 펼친 한 팀의 실제 곡 재생 시간 합계.
class SetlistDurationSummary extends ConsumerWidget {
  const SetlistDurationSummary({
    super.key,
    required this.concertId,
    required this.bandId,
  });

  final int concertId;
  final int bandId;

  static const loadingKey = ValueKey('setlistDuration_loading');
  static const retryKey = ValueKey('setlistDuration_retry');
  static const unknownKey = ValueKey('setlistDuration_unknown');
  static const unavailableKey = ValueKey('setlistDuration_unavailable');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = setlistProvider((concertId: concertId, bandId: bandId));
    final state = ref.watch(provider);
    final style = context.textStyles.caption1Medium.copyWith(
      color: context.colors.labelNeutral,
    );
    return Semantics(
      liveRegion: true,
      child: state.when(
        skipLoadingOnRefresh: false,
        loading: () => Text('곡 재생 시간을 불러오는 중…', key: loadingKey, style: style),
        data: (setlist) {
          final seconds = setlistDurationSeconds(setlist.songs);
          return Text(
            seconds == null
                ? '곡 재생 시간 미정'
                : '총 곡 재생 시간 ${formatDuration(seconds)}',
            key: seconds == null ? unknownKey : null,
            style: style,
          );
        },
        error: (error, _) {
          if (error case ApiException(statusCode: 403 || 404)) {
            return Text(
              '이 팀의 셋리스트를 볼 수 없어요.',
              key: unavailableKey,
              style: style,
            );
          }
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('곡 재생 시간을 불러오지 못했어요.', style: style),
              TextButton(
                key: retryKey,
                onPressed: () => ref.read(provider.notifier).retry(),
                child: const Text('다시 시도'),
              ),
            ],
          );
        },
      ),
    );
  }
}
