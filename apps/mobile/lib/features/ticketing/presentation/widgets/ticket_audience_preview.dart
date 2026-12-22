import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/replay_mask.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_preview_concert.dart';
import 'ticket_concert_poster.dart';
import 'ticket_preview_setlists.dart';
import 'ticket_price_format.dart';

/// 티켓을 개설하기 전에 관객에게 공개할 값만 보여주는 공연 페이지.
class TicketAudiencePreview extends StatefulWidget {
  const TicketAudiencePreview({
    super.key,
    required this.draft,
    required this.concert,
    this.concertTitle,
    this.concertPlace,
    required this.venueMap,
    this.concertStart,
    this.loadPreviewBands,
    this.initialBands,
  });

  final LiveTicketPageDraft draft;
  final TicketPreviewConcert concert;
  final String? concertTitle;
  final String? concertPlace;

  /// 공연 기본 정보에서 확정한 좌표와 마커를 그대로 보여 준다.
  final Widget venueMap;
  final DateTime? concertStart;
  final Future<List<TicketPreviewBand>> Function()? loadPreviewBands;
  final Future<List<TicketPreviewBand>>? initialBands;

  @override
  State<TicketAudiencePreview> createState() => _TicketAudiencePreviewState();
}

class _TicketAudiencePreviewState extends State<TicketAudiencePreview> {
  Future<List<TicketPreviewBand>>? _bands;

  @override
  void initState() {
    super.initState();
    _load(initial: widget.initialBands);
  }

  @override
  void didUpdateWidget(TicketAudiencePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialBands != oldWidget.initialBands ||
        widget.loadPreviewBands != oldWidget.loadPreviewBands) {
      _load(initial: widget.initialBands);
    }
  }

  void _load({Future<List<TicketPreviewBand>>? initial}) {
    final loader = widget.loadPreviewBands;
    _bands = initial ?? (loader == null ? null : Future.sync(loader));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<TicketPreviewBand>>(
    future: _bands,
    builder: (context, snapshot) {
      final request = _bands;
      final loaded = snapshot.connectionState == ConnectionState.done;
      final bands = loaded ? snapshot.data : null;
      final concert = widget.concert;
      final draft = widget.draft;
      final free = draft.price == null;
      final start = widget.concertStart;
      final deadline = draft.cancelDeadline ?? start;
      final place = widget.concertPlace?.trim() ?? '';
      final address = concert.address?.trim() ?? '';
      final location = [
        if (place.isNotEmpty) place,
        if (address.isNotEmpty && address != place) address,
      ];
      final phone = draft.contactPhone?.trim() ?? '';
      final link = draft.contactLink?.trim() ?? '';
      final end = formatLocalTime(concert.endTime);
      final time = start == null ? null : _dateTime(start);
      final styles = context.textStyles;
      final colors = context.colors;
      return DefaultTextStyle(
        style: styles.body1Regular.copyWith(color: colors.labelNormal),
        child: ColoredBox(
          color: colors.backgroundAlternative,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 정보 탭처럼 네이티브 지도와 앞뒤 본문의 합성 경계를 나눈다.
              RepaintBoundary(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TicketConcertPoster(url: concert.posterImageUrl),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.x5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.x2,
                        children: [
                          Wrap(
                            spacing: AppSpacing.x1,
                            runSpacing: AppSpacing.x1,
                            children: [
                              AppTag(
                                label: '접수 중',
                                size: AppTagSize.medium,
                                backgroundColor: colors.interactionInactive,
                                foregroundColor: colors.accentText,
                              ),
                              if (free)
                                AppTag(
                                  label: '무료',
                                  size: AppTagSize.medium,
                                  style: AppTagStyle.filled,
                                  backgroundColor: colors.actionFill,
                                ),
                            ],
                          ),
                          Text(
                            widget.concertTitle ?? '공연',
                            style: styles.head.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                          if (concert.genres.isNotEmpty)
                            Text(
                              concert.genres.join(', '),
                              style: styles.caption1Regular.copyWith(
                                color: colors.labelNeutral,
                              ),
                            ),
                          _DetailRow(
                            label: '일시',
                            compact: true,
                            value: time == null
                                ? '미정'
                                : (end == null ? time : '$time - $end'),
                          ),
                          if (bands != null && bands.isNotEmpty)
                            _DetailRow(
                              label: '출연',
                              compact: true,
                              value: bands.map((band) => band.name).join(', '),
                            ),
                        ],
                      ),
                    ),
                    if (draft.intro case final intro? when intro.isNotEmpty)
                      _Section(title: '공연 소개', children: [Text(intro)]),
                  ],
                ),
              ),
              RepaintBoundary(
                child: _Section(
                  title: '장소',
                  spacing: AppSpacing.x2,
                  children: [
                    Text(
                      location.isEmpty ? '미정' : location.join(' | '),
                      style: styles.caption1Regular.copyWith(
                        color: colors.labelNeutral,
                      ),
                    ),
                    Semantics(
                      key: const ValueKey('ticketPreview_venueMap'),
                      label: '${place.isEmpty ? '공연장' : place} 위치 지도',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: ColoredBox(
                          color: colors.fillStrong,
                          child: SizedBox(
                            // Figma 2216:136070 · MapPreview
                            height: 110,
                            child: widget.venueMap,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              RepaintBoundary(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (draft.notice case final notice? when notice.isNotEmpty)
                      _Section(title: '유의 사항', children: [Text(notice)]),
                    _Section(
                      title: '티켓',
                      spacing: AppSpacing.x3,
                      children: [
                        _DetailRow(
                          label: '티켓 가격',
                          value: formatTicketPrice(draft.price),
                          emphasized: true,
                        ),
                        _DetailRow(
                          label: '신청 마감',
                          value: time ?? '공연 시작 시각',
                          emphasized: true,
                        ),
                      ],
                    ),
                    if (_bands != null)
                      _Section(
                        title: '출연 순서와 셋리스트',
                        spacing: AppSpacing.x3,
                        children: [
                          if (!loaded)
                            const LoadingView()
                          else if (snapshot.hasError) ...[
                            const Text('출연 정보를 불러오지 못했어요.'),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: AppButton(
                                variant: AppButtonVariant.weak,
                                key: const ValueKey('ticketPreview_retryBands'),
                                size: AppButtonSize.small,
                                label: '다시 시도',
                                onPressed: () {
                                  if (identical(request, _bands)) {
                                    setState(_load);
                                  }
                                },
                              ),
                            ),
                          ] else if (bands == null || bands.isEmpty)
                            const Text('등록된 출연 팀이 없어요.')
                          else
                            TicketPreviewSetlists(bands: bands),
                        ],
                      ),
                    _Section(
                      title: '예매 안내',
                      spacing: AppSpacing.x2,
                      children: [
                        const Text('1. 예매하기에서 신청하고 비밀번호 4자리를 정해요.'),
                        if (free)
                          const Text('2. 신청이 완료되면 내 티켓의 QR을 현장에서 보여주세요.')
                        else ...[
                          const Text(
                            '2. 온라인 입금은 신청한 입금자명으로 송금해 주세요. 입금이 확인되면 QR이 발급돼요.',
                          ),
                          const Text(
                            '3. 현장 결제는 신청 즉시 QR이 발급돼요. 현장에서 내 티켓의 QR을 보여주세요.',
                          ),
                        ],
                      ],
                    ),
                    _Section(
                      title: free ? '취소 안내' : '취소와 환불',
                      spacing: AppSpacing.x3,
                      children: [
                        _DetailRow(
                          label: '취소 마감',
                          value: deadline == null
                              ? '공연 시작 시각'
                              : _dateTime(deadline),
                          emphasized: true,
                        ),
                        if (!free)
                          const _DetailRow(
                            label: '환불 규정',
                            value: '환불 관련 요청은 주최 측에게 문의 바랍니다.',
                          ),
                      ],
                    ),
                    if (phone.isNotEmpty || link.isNotEmpty)
                      _Section(
                        title: '문의',
                        spacing: AppSpacing.x3,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: colors.fillStrong,
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                            ),
                            padding: const EdgeInsets.all(AppSpacing.x4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: AppSpacing.x2_5,
                              children: [
                                if (phone.isNotEmpty)
                                  ReplayMask(
                                    child: _DetailRow(
                                      label: '전화',
                                      compact: true,
                                      value: phone,
                                      emphasized: true,
                                    ),
                                  ),
                                if (link.isNotEmpty)
                                  _DetailRow(
                                    label:
                                        Uri.tryParse(link)?.host
                                                .toLowerCase() ==
                                            'open.kakao.com'
                                        ? '오픈채팅'
                                        : '문의 링크',
                                    value: link,
                                    compact: true,
                                    emphasized: true,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ColoredBox(
                      color: colors.lineNormal,
                      child: const SizedBox(height: AppSpacing.x2_5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _dateTime(DateTime instant) {
  final seoul = instant.toUtc().add(const Duration(hours: 9));
  final iso = seoul.toIso8601String();
  return '${formatLocalDate(iso.substring(0, 10))} ${iso.substring(11, 16)}';
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.spacing = AppSpacing.x2_5,
  });

  final String title;
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ColoredBox(
        color: context.colors.lineNormal,
        child: const SizedBox(height: AppSpacing.x2_5),
      ),
      Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: spacing,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: context.textStyles.title2Bold.copyWith(
                  color: context.colors.labelNormal,
                ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.compact = false,
  });

  final String label;
  final String value;
  final bool emphasized;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.x4,
    children: [
      SizedBox(
        width: compact ? AppSpacing.x8 + AppSpacing.x6 : AppSpacing.x8 * 2,
        child: Text(
          label,
          style: context.textStyles.caption1Regular.copyWith(
            color: context.colors.labelNeutral,
          ),
        ),
      ),
      Expanded(
        child: Text(
          value,
          style:
              (emphasized
                      ? context.textStyles.body1Bold
                      : context.textStyles.body1Regular)
                  .copyWith(color: context.colors.labelNormal),
        ),
      ),
    ],
  );
}
