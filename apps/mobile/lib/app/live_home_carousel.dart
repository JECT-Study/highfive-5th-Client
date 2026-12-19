import 'package:flutter/material.dart';

import '../features/performances/models/concert_status.dart';
import '../features/performances/models/my_concert.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/home/home_show_card.dart';

/// Figma 2217:123548. 현재 카드의 실제 높이를 쓰고 양옆은 목록 응답만으로 그린다.
/// 옆 카드가 조금 보이는 동안에도 입장·명단 조회는 선택한 한 건에만 연결한다.
class LiveHomeCarousel extends StatelessWidget {
  const LiveHomeCarousel({
    super.key,
    required this.concerts,
    required this.today,
    required this.index,
    required this.onSelected,
    required this.current,
    this.onCreate,
  });

  final List<MyConcert> concerts;
  final DateTime today;
  final int index;
  final ValueChanged<int> onSelected;
  final Widget current;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: HomeShowCard.horizontalInset,
      ),
      child: LayoutBuilder(
        builder: (_, constraints) {
          final width = constraints.maxWidth;
          return _Strip(
            // 폴딩·회전·목록 순서 변경 시 같은 공연을 새 폭에 맞춘다.
            key: ValueKey((
              width,
              concerts.map((c) => c.concertId).join(','),
              onCreate != null,
            )),
            width: width,
            index: index,
            concerts: concerts,
            today: today,
            onSelected: onSelected,
            onCreate: onCreate,
            current: current,
          );
        },
      ),
    );
  }
}

class _Strip extends StatefulWidget {
  const _Strip({
    super.key,
    required this.width,
    required this.index,
    required this.concerts,
    required this.today,
    required this.onSelected,
    required this.onCreate,
    required this.current,
  });

  final double width;
  final int index;
  final List<MyConcert> concerts;
  final DateTime today;
  final ValueChanged<int> onSelected;
  final VoidCallback? onCreate;
  final Widget current;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  late final _controller = ScrollController(
    initialScrollOffset: widget.width * widget.index,
    keepScrollOffset: false,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final concerts = widget.concerts;
    final count = concerts.length + (widget.onCreate == null ? 0 : 1);
    const gap = AppSpacing.x2_5 / 2;
    return NotificationListener<ScrollEndNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
            notification.metrics.axis != Axis.horizontal) {
          return false;
        }
        final index = (notification.metrics.pixels / widget.width)
            .round()
            .clamp(0, count - 1);
        if (index != widget.index) widget.onSelected(index);
        return false;
      },
      child: SingleChildScrollView(
        key: const ValueKey('home_concertCarousel'),
        controller: _controller,
        physics: const PageScrollPhysics(),
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: SizedBox(
          width: count * widget.width,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: widget.width * widget.index + gap,
                  end: widget.width * (count - widget.index - 1) + gap,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: HomeShowAddCard.minHeight,
                  ),
                  child: Center(
                    child: widget.index == concerts.length
                        ? _addCard(active: true)
                        : widget.current,
                  ),
                ),
              ),
              for (var i = 0; i < count; i++)
                if (i != widget.index)
                  PositionedDirectional(
                    start: widget.width * i + gap,
                    top: 0,
                    bottom: 0,
                    width: widget.width - gap * 2,
                    child: ExcludeSemantics(
                      child: ExcludeFocus(
                        child: IgnorePointer(
                          child: Center(
                            child: i == concerts.length
                                ? _addCard(active: false)
                                : _preview(
                                    concerts[i],
                                    adjacent: (widget.index - i).abs() == 1,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addCard({required bool active}) => SizedBox(
    width: double.infinity,
    child: HomeShowAddCard(
      label: '공연 열고\n팀 모집하기',
      onTap: active ? widget.onCreate : null,
    ),
  );

  // 옆으로 넘기는 동안에도 선택 후와 같은 카드 머리를 보인다. 집계·동작은 선택 후에만 연결한다.
  Widget _preview(MyConcert concert, {required bool adjacent}) {
    final type = concert.cardType(widget.today);
    final day = type == HomeShowCardType.dDay;
    final time = day ? formatLocalTime(concert.startTime) : null;
    return SizedBox(
      height: HomeShowCard.summaryHeight,
      child: HomeShowCard(
        type: type,
        statusLabel: concert.cardStatus(widget.today),
        title: time == null ? concert.title : '오늘 $time 공연이에요!',
        roleLabel: day ? null : (concert.isHost ? '주최' : '참여'),
        poster: adjacent ? concert.cardPoster : null,
        details: time == null ? concert.cardDetails(null) : [concert.title],
      ),
    );
  }
}

/// 목록에서 확인할 수 있는 정보만 사용한다. 집계와 권한은 선택한 공연의 응답을 따른다.
extension HomeCardDetails on MyConcert {
  HomeShowCardType cardType(DateTime today) =>
      daysUntilLocalDate(performDate, today) == 0
      ? HomeShowCardType.dDay
      : HomeShowCardType.summary;

  String cardStatus(DateTime today) {
    if (cardType(today) == HomeShowCardType.dDay) return '공연 당일';
    return switch (status) {
      ConcertStatus.selling => '티켓 판매 중',
      ConcertStatus.salePaused => '판매 일시중지',
      ConcertStatus.saleClosed => '판매 마감',
      _ => '운영 정보 확인 중',
    };
  }

  NetworkImage? get cardPoster => switch (posterImageUrl) {
    final url? when url.trim().isNotEmpty => NetworkImage(url),
    _ => null,
  };

  List<String> cardDetails(int? teamCount) => [
    ?formatLocalMonthDay(performDate),
    if (area?.trim().isNotEmpty == true) area!,
    if (teamCount != null) '$teamCount팀',
  ];
}
