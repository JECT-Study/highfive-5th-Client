import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../models/concert_venue.dart';
import '../widgets/concert_venue_map.dart';

/// Figma 합동공연 생성 → 위치 확인 (2217:123503).
class ConcertVenueConfirmationView extends StatefulWidget {
  const ConcertVenueConfirmationView({
    super.key,
    required this.venue,
    required this.nativeAppKey,
  });

  static const detailKey = ValueKey('venueConfirmation_detail');
  static const confirmKey = ValueKey('venueConfirmation_confirm');
  static const searchAgainKey = ValueKey('venueConfirmation_searchAgain');

  final ConcertVenue venue;
  final String nativeAppKey;

  @override
  State<ConcertVenueConfirmationView> createState() =>
      _ConcertVenueConfirmationViewState();
}

class _ConcertVenueConfirmationViewState
    extends State<ConcertVenueConfirmationView> {
  final _detail = TextEditingController();

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  void _close([ConcertVenue? selection]) {
    if (ModalRoute.isCurrentOf(context) == true) {
      Navigator.pop(context, selection);
    }
  }

  bool get _invalidName {
    final name = widget.venue.name.trim();
    return name.isEmpty || name.length > ConcertVenue.nameMaxLength;
  }

  bool _invalidAddress(ConcertVenue venue) =>
      venue.address.length > ConcertVenue.addressMaxLength;

  void _confirm() {
    final selected = widget.venue.withAddressDetail(_detail.text);
    if (selected.coordinates == null ||
        _invalidName ||
        _invalidAddress(selected)) {
      return;
    }
    _close(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: '위치 확인',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로 가기',
          onPressed: _close,
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (widget.venue.coordinates == null) {
      return SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ErrorView(
              message: '이 장소의 위치를 지도에서 확인할 수 없어요. 다른 장소를 검색해 주세요.',
              actionLabel: '다시 검색',
              actionKey: ConcertVenueConfirmationView.searchAgainKey,
              onAction: _close,
            ),
          ),
        ),
      );
    }
    return SafeArea(
      top: false,
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ConcertVenueMap(
                venue: widget.venue,
                nativeAppKey: widget.nativeAppKey,
              ),
            ),
            // 키보드나 큰 글꼴로 시트가 길어져도 지도와 입력 영역을 함께 볼 수 있다.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * .75,
              ),
              // 둥근 모서리 뒤의 지도 영역을 구분하되 SDK 저작권 로고는 덮지 않는다.
              child: ColoredBox(
                color: context.colors.fillStrong,
                child: SingleChildScrollView(
                  child: AppBottomSheet(child: _buildForm(context)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final colors = context.colors;
    final styles = context.textStyles;
    final venue = widget.venue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.x1),
          child: Text(
            '이 장소가 맞나요?',
            style: styles.title2SemiBold.copyWith(color: colors.labelNormal),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x0_5,
          children: [
            Text(
              venue.name,
              style: styles.body1Medium.copyWith(color: colors.labelNormal),
            ),
            if (venue.address.isNotEmpty)
              Text(
                venue.address,
                style: styles.caption1Medium.copyWith(
                  color: colors.labelNeutral,
                ),
              ),
          ],
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _detail,
          builder: (context, input, _) {
            final selected = venue.withAddressDetail(input.text);
            final invalidAddress = _invalidAddress(selected);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x4,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.x3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x1_5,
                    children: [
                      Text(
                        '상세 주소 (선택)',
                        style: styles.caption1Medium.copyWith(
                          color: colors.labelNeutral,
                        ),
                      ),
                      AppTextField(
                        key: ConcertVenueConfirmationView.detailKey,
                        controller: _detail,
                        radius: AppRadius.full,
                        hintText: '예: 3층 302호',
                        textInputAction: TextInputAction.done,
                        invalid: invalidAddress,
                      ),
                      if (_invalidName || invalidAddress)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _invalidName
                                ? '등록할 수 없는 장소명이에요. 다른 장소를 검색해 주세요.'
                                : '기본 주소와 상세 주소를 합쳐 ${ConcertVenue.addressMaxLength}자까지 입력할 수 있어요.',
                            style: styles.caption1Medium.copyWith(
                              color: colors.statusDestructive,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Row(
                  spacing: AppSpacing.x2,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: AppButton(
                          key: ConcertVenueConfirmationView.searchAgainKey,
                          variant: AppButtonVariant.weak,
                          label: '다시 검색',
                          onPressed: _close,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: AppButton(
                          key: ConcertVenueConfirmationView.confirmKey,
                          label: '이 장소로 선택',
                          onPressed: _invalidName || invalidAddress
                              ? null
                              : _confirm,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
