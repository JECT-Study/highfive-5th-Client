import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../features/performances/models/concert_status.dart';
import '../features/performances/models/my_concert.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/theme/app_typography.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/home/home_show_card.dart';

/// Figma 2217:123548. 현재·양옆·추가 카드가 목록에 맞춘 높이 하나를 같이 써서 넘기는 동안 크기가 바뀌지 않는다.
/// 판매 단계 공연만 있으면 요약 카드 높이를, 공연 당일·판매 전 공연이 섞이면 [cardHeight]를 쓴다.
/// 양옆은 목록 응답만으로 그린다.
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

  /// 공연 당일·판매 전 공연이 있는 목록과 목록을 읽기 전 자리표시가 함께 쓰는 카드 높이.
  /// 선택한 공연과 응답에 따라 달라지지 않고 글자 크기 설정에 따라서만 늘어난다.
  /// 글자를 줄여도 기본 높이보다 작아지지 않아 포스터와 아래 버튼을 가리지 않는다.
  static double cardHeight(BuildContext context) =>
      _height(context, _baseCardHeight, _growingLines);

  // 판매 단계 요약 카드만 있는 목록의 높이. 기본 글자에서는 시안의 요약 카드와 추가 카드 중 높은 쪽이다.
  static double _summaryHeight(BuildContext context) => _height(
    context,
    math.max(HomeShowCard.summaryHeight, HomeShowAddCard.minHeight),
    _summaryGrowingLines,
  );

  /// 목록과 첫 로딩 전환이 함께 쓰는 높이. 실제 카드 내용이 더 높으면 그만큼 늘어난다.
  static double listHeight(
    BuildContext context,
    List<MyConcert> concerts,
    DateTime today,
  ) => concerts.every((concert) => concert.showsSalesSummary(today))
      ? _summaryHeight(context)
      : cardHeight(context);

  static double _height(BuildContext context, double base, List<double> lines) {
    final scaler = MediaQuery.textScalerOf(context);
    final grown = lines.fold<double>(
      0,
      (sum, size) => sum + scaler.scale(size) - size,
    );
    // 글자 줄은 본문 행간 토큰(1.4)으로 잡아 글꼴 기본 행간(약 1.2)보다 넉넉하다.
    return base + math.max(0.0, grown) * AppLineHeight.body1;
  }

  // 기본 글자 크기에서 한 줄짜리 카드 중 가장 높은 카드를 담는다. Pretendard 기준 공연 당일(배지·제목·
  // 정보 줄, 입장 현황, 높이 46 동작 두 개)이 295, 개설 전(포스터, 밴드 한 줄, 개설 버튼)이 302다.
  static const _baseCardHeight = 304.0;

  // 글자를 키우면 함께 늘어나는 줄. 당일 카드의 배지·제목·정보 줄·현황 설명·현황 값과 큰 글자에서
  // 둘째 줄로 넘어가는 마감 안내에, 개설 전 카드에만 있는 밴드 이름 줄을 더한다. 개설 전 카드의
  // 나머지 줄(배지·제목·정보, 다음 줄로 내려간 역할 배지, 두 줄이 된 밴드 제목)은 같거나 큰 당일 줄이 덮는다.
  // 밴드는 한 줄만 보이므로(HomeShowCard 참고) 개설 전 카드도 이 높이 안에 들어간다.
  static const _growingLines = [
    AppFontSize.tag,
    AppFontSize.title1,
    AppFontSize.caption1,
    AppFontSize.caption1,
    AppFontSize.body1,
    AppFontSize.body1,
    AppFontSize.tag,
  ];

  // 요약 카드에서 글자를 키우면 늘어나는 줄. 상태 배지, 좁은 폭에서 다음 줄로 내려간 역할 배지, 제목,
  // 정보 줄, 집계 설명과 값이다. 추가 카드의 두 줄은 이보다 덜 늘어난다.
  static const _summaryGrowingLines = [
    AppFontSize.tag,
    AppFontSize.tag,
    AppFontSize.title1,
    AppFontSize.caption1,
    AppFontSize.caption1,
    AppFontSize.title2,
  ];

  @override
  Widget build(BuildContext context) {
    // 목록만으로 모두 판매 단계 요약 카드라면 공연 당일·판매 전 카드의 자리를 비워 두지 않는다.
    final height = listHeight(context, concerts, today);
    return HomeShowCardExtent(
      height: height,
      child: Padding(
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
              height: height,
              index: index,
              concerts: concerts,
              today: today,
              onSelected: onSelected,
              onCreate: onCreate,
              current: current,
            );
          },
        ),
      ),
    );
  }
}

class _Strip extends StatefulWidget {
  const _Strip({
    super.key,
    required this.width,
    required this.height,
    required this.index,
    required this.concerts,
    required this.today,
    required this.onSelected,
    required this.onCreate,
    required this.current,
  });

  final double width;
  final double height;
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
                // 부모 높이가 정해져 있어도 카드는 위에 붙여 같은 높이로 그린다. 알림은 카드 아래에 이어 붙는다.
                child: Align(
                  alignment: Alignment.topCenter,
                  child: widget.index == concerts.length
                      ? _addCard(active: true)
                      : widget.current,
                ),
              ),
              for (var i = 0; i < count; i++)
                if (i != widget.index)
                  PositionedDirectional(
                    start: widget.width * i + gap,
                    top: 0,
                    width: widget.width - gap * 2,
                    height: widget.height,
                    child: ExcludeSemantics(
                      child: ExcludeFocus(
                        child: IgnorePointer(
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
    return HomeShowCard(
      type: type,
      statusLabel: concert.cardStatus(widget.today),
      title: time == null ? concert.title : '오늘 $time 공연이에요!',
      roleLabel: day ? null : (concert.isHost ? '주최' : '참여'),
      poster: adjacent ? concert.cardPoster : null,
      details: time == null ? concert.cardDetails(null) : [concert.title],
    );
  }
}

/// 목록에서 확인할 수 있는 정보만 사용한다. 집계와 권한은 선택한 공연의 응답을 따른다.
extension HomeCardDetails on MyConcert {
  HomeShowCardType cardType(DateTime today) =>
      daysUntilLocalDate(performDate, today) == 0
      ? HomeShowCardType.dDay
      : HomeShowCardType.summary;

  /// 목록만으로 판매 단계 요약 카드로 그릴 수 있는지. 공연 상태 SELLING은 티켓 신청 페이지를 만들 때
  /// 바뀌므로 요약 카드 응답을 받는다고 보고 높이를 고른다. 다만 목록과 티켓 페이지는 따로 읽어
  /// 시점이 다르고, 앱은 목록 상태로 페이지 유무를 추정하지 않는다. 선택한 카드는 티켓 페이지 응답을 따르고,
  /// 그 응답이 개설 전 카드(미개설 TICKET_001)면 그 카드만 내용만큼 늘어난다(HomeShowCardExtent 참고).
  bool showsSalesSummary(DateTime today) =>
      cardType(today) == HomeShowCardType.summary &&
      switch (status) {
        ConcertStatus.selling ||
        ConcertStatus.salePaused ||
        ConcertStatus.saleClosed => true,
        _ => false,
      };

  String cardStatus(DateTime today) {
    if (cardType(today) == HomeShowCardType.dDay) return '공연 당일';
    return switch (status) {
      // 공연 상태 SELLING은 티켓 신청 페이지를 만들었다는 뜻이지 지금 판매 중이라는 뜻이 아니다. 페이지는
      // 일시중지·마감될 수 있고 공연 시작 뒤에는 마감으로 응답된다. 그래서 이 공연의 티켓 페이지 응답이
      // 오기 전(옆 카드·로딩 중)에는 판매 중이라고 쓰지 않고 확인 중으로 둔다.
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
