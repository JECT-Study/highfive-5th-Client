import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/ticket_preview_concert.dart';

/// 관객에게 보이는 출연 팀 순서와 서버가 제공한 곡 미리보기.
class TicketPreviewSetlists extends StatelessWidget {
  const TicketPreviewSetlists({super.key, required this.bands});

  final List<TicketPreviewBand> bands;

  @override
  Widget build(BuildContext context) {
    final firstWithSongs = bands.indexWhere(
      (band) => band.setlistPreview.isNotEmpty,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        for (final (index, band) in bands.indexed)
          _BandCard(
            key: ObjectKey(band),
            band: band,
            initiallyExpanded: index == firstWithSongs,
          ),
      ],
    );
  }
}

class _BandCard extends StatefulWidget {
  const _BandCard({
    super.key,
    required this.band,
    required this.initiallyExpanded,
  });

  final TicketPreviewBand band;
  final bool initiallyExpanded;

  @override
  State<_BandCard> createState() => _BandCardState();
}

class _BandCardState extends State<_BandCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final band = widget.band;
    final colors = context.colors;
    final styles = context.textStyles;
    final songs = band.setlistPreview;
    final canExpand = songs.isNotEmpty;
    final open = canExpand && _expanded;
    final meta = [
      if (band.genres.isNotEmpty) band.genres.join(', '),
      if (band.memberCount case final count?) '$count명',
    ].join(' | ');
    final status = open
        ? '셋리스트 접기'
        : band.setlistTotalCount > 0
        ? '셋리스트 ${band.setlistTotalCount}곡'
        : '셋리스트 미등록';
    final secondary = styles.caption1Regular.copyWith(
      color: colors.labelSupporting,
    );

    return Material(
      color: colors.fillStrong,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: canExpand,
            expanded: canExpand ? open : null,
            child: InkWell(
              onTap: canExpand
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.x3_5),
                child: Row(
                  spacing: AppSpacing.x3,
                  children: [
                    if (band.order case final order?)
                      Text(
                        '$order',
                        style: styles.body1Regular.copyWith(
                          color: colors.labelNeutral,
                        ),
                      ),
                    ClipOval(
                      child: SizedBox.square(
                        dimension: AppSpacing.x7_5,
                        child: ColoredBox(
                          color: colors.backgroundAlternative,
                          child: band.imageUrl == null
                              ? null
                              : Image(
                                  image: thumbnailImage(
                                    context,
                                    NetworkImage(band.imageUrl!),
                                    AppSpacing.x7_5,
                                  ),
                                  fit: BoxFit.cover,
                                  excludeFromSemantics: true,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.x0_5,
                        children: [
                          Text(
                            band.name,
                            style: styles.body1Bold.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                          if (meta.isNotEmpty)
                            Text(
                              meta,
                              style: styles.caption1Regular.copyWith(
                                color: colors.labelNeutral,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Flexible(
                      flex: 2,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: AppSpacing.x1,
                        children: [
                          Flexible(
                            child: Text(
                              status,
                              textAlign: TextAlign.end,
                              style: secondary,
                            ),
                          ),
                          if (canExpand)
                            RotatedBox(
                              quarterTurns: open ? 2 : 0,
                              child: AppIcon(
                                AppIcons.chevronDown,
                                size: AppSpacing.x4,
                                color: colors.labelSupporting,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x5,
                0,
                AppSpacing.x5,
                AppSpacing.x3_5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x2,
                children: [
                  for (final (index, song) in songs.indexed)
                    Text('${index + 1}  $song', style: secondary),
                  if (songs.length < band.setlistTotalCount)
                    Text(
                      '전체 ${band.setlistTotalCount}곡 중 ${songs.length}곡 미리보기',
                      style: secondary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
