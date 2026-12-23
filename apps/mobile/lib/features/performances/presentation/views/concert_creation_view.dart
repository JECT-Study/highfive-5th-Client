import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../bands/models/band_rules.dart' show customNameMaxLength;
import '../../models/concert_creation_failure.dart';
import '../../models/concert_draft.dart';
import '../../models/concert_genre.dart';
import '../../models/concert_venue.dart';
import '../../models/host_band.dart';
import '../providers/concert_creation_providers.dart';
import '../view_models/concert_creation_view_model.dart';
import '../widgets/concert_poster_input.dart';
import '../widgets/perform_date_sheet.dart';
import '../widgets/concert_form_fields.dart';

/// 합동공연 만들기 화면 (Figma `공연열고 팀 모집` 2217:123040).
/// 항목 순서와 입력 방식은 공연 정보 수정 화면과 같다 (`concert_form_fields.dart`).
///
/// 주최 밴드는 연 쪽(밴드 선택 시트, 나중에 밴드 프로필)이 정해 [hostBand]로 넘긴다.
/// 이 화면은 경로를 모르고, 닫기와 만든 뒤 이동은 [onClose]·[onCreated]로 라우터에 맡긴다.
///
/// 선택 정보의 저장 범위는 docs/api/concert-create.md를 따른다.
class ConcertCreationView extends ConsumerStatefulWidget {
  const ConcertCreationView({
    super.key,
    required this.hostBand,
    required this.onClose,
    required this.onCreated,
    required this.onSearchVenue,
  });

  final HostBand hostBand;
  final VoidCallback onClose;

  /// 서버가 만든 공연 ID를 받는다.
  final ValueChanged<int> onCreated;
  final Future<ConcertVenue?> Function() onSearchVenue;

  static const formKey = ValueKey('concertCreation_form');
  static const titleKey = ValueKey('concertCreation_title');
  static const genreCustomNameKey = ValueKey('concertCreation_genreCustomName');
  static const performDateKey = ValueKey('concertCreation_performDate');
  static const timeUndecidedKey = ValueKey('concertCreation_timeUndecided');
  static const startTimeKey = ValueKey('concertCreation_startTime');
  static const endTimeKey = ValueKey('concertCreation_endTime');
  static const venueKey = ValueKey('concertCreation_venue');
  static const addressKey = ValueKey('concertCreation_address');
  static const venueUndecidedKey = ValueKey('concertCreation_venueUndecided');
  static const rentalFeeKey = ValueKey('concertCreation_rentalFee');
  static const rentalFeeUndecidedKey = ValueKey(
    'concertCreation_rentalFeeUndecided',
  );
  static const submitKey = ValueKey('concertCreation_submit');

  @override
  ConsumerState<ConcertCreationView> createState() =>
      _ConcertCreationViewState();
}

class _ConcertCreationViewState extends ConsumerState<ConcertCreationView> {
  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  final _title = TextEditingController();
  final _genreCustomName = TextEditingController();
  final _performDateLabel = TextEditingController();
  final _place = TextEditingController();
  final _address = TextEditingController();
  final _genres = <ConcertGenre>{};
  final _sectionKeys = {
    for (final field in ConcertDraftField.values) field: GlobalKey(),
  };
  int _recruitTeamCount = ConcertDraft.minRecruitTeamCount;
  DateTime? _performDate;
  ConcertVenue? _venue;
  PickedPhoto? _poster;
  bool _pickingVenue = false;
  bool _pickingTime = false;

  // Figma: 처음에는 "아직 미정이에요"가 체크돼 있다.
  bool _timeUndecided = true;
  String _startTime = '';
  String _endTime = '';
  bool _rentalFeeUndecided = true;
  String _rentalFee = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(concertCreationViewModelProvider.notifier)
          .restore(widget.hostBand);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _genreCustomName.dispose();
    _performDateLabel.dispose();
    _place.dispose();
    _address.dispose();
    super.dispose();
  }

  void _submit() => ref
      .read(concertCreationViewModelProvider.notifier)
      .submit(
        widget.hostBand,
        ConcertDraft(
          title: _title.text,
          genres: Set.of(_genres),
          genreCustomName: _genreCustomName.text,
          recruitTeamCount: _recruitTeamCount,
          performDate: _performDate,
          timeUndecided: _timeUndecided,
          startTimeText: _startTime,
          endTimeText: _endTime,
          venue: _venue,
          rentalFeeUndecided: _rentalFeeUndecided,
          rentalFeeText: _rentalFee,
        ),
        poster: _poster,
      );

  Future<void> _pickVenue() async {
    if (_pickingVenue) return;
    _pickingVenue = true;
    try {
      final session = ref.read(concertCreationSessionProvider);
      final picked = await widget.onSearchVenue();
      if (mounted &&
          picked != null &&
          identical(session, ref.read(concertCreationSessionProvider))) {
        _setVenue(picked);
      }
    } finally {
      _pickingVenue = false;
    }
  }

  void _setVenue(ConcertVenue? venue) {
    setState(() {
      _venue = venue;
      _place.text = venue?.name ?? '';
      _address.text = venue?.address ?? '';
    });
  }

  Future<void> _pickPerformDate() async {
    final picked = await showPerformDateSheet(
      context,
      today: ref.read(concertTodayProvider)(),
      initialDate: _performDate,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _performDate = picked;
      _performDateLabel.text =
          '${picked.year}.${_twoDigits(picked.month)}.${_twoDigits(picked.day)}'
          ' (${_weekdays[picked.weekday - DateTime.monday]})';
    });
  }

  Future<void> _pickTime({required bool start}) async {
    if (_pickingTime) return;
    _pickingTime = true;
    try {
      final picked = await pickConcertTime(
        context,
        start: start,
        startTime: _startTime,
        endTime: _endTime,
      );
      if (picked == null || !mounted) return;
      setState(() {
        if (start) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    } finally {
      _pickingTime = false;
    }
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  void _onStateChanged(
    ConcertCreationState? previous,
    ConcertCreationState next,
  ) {
    if (next.concertId case final concertId? when previous?.concertId == null) {
      widget.onCreated(concertId);
      return;
    }
    if (next.errors.isNotEmpty && !identical(next.errors, previous?.errors)) {
      _revealFirstError(next.errors);
    }
    if (next.failure case final failure? when previous?.failure != failure) {
      _showFailure(failure);
    }
  }

  /// 만들기가 막히면 첫 오류 칸을 화면에 보인다. 안내는 오류 위젯의 liveRegion으로 읽는다.
  void _revealFirstError(Map<ConcertDraftField, ConcertDraftError> errors) {
    final field = ConcertDraftField.values.firstWhere(errors.containsKey);
    final target = _sectionKeys[field]!.currentContext;
    if (target != null) {
      unawaited(
        Scrollable.ensureVisible(target, duration: kThemeAnimationDuration),
      );
    }
  }

  Future<void> _showFailure(ConcertCreationFailureReason reason) async {
    final (title, message) = switch (reason) {
      ConcertCreationFailureReason.unavailable => (
        '아직 실제 공연을 만들 수 없어요',
        '실서버 공연 만들기는 현재 이용할 수 없어요.',
      ),
      ConcertCreationFailureReason.invalidInput => (
        '입력한 내용을 확인해 주세요',
        '서버가 입력값을 받지 않았어요. 고친 뒤 다시 만들어 주세요.',
      ),
      ConcertCreationFailureReason.pastDate => (
        '공연 날짜를 확인해 주세요',
        '오늘이나 그 이후 날짜만 고를 수 있어요.',
      ),
      ConcertCreationFailureReason.forbidden => (
        '공연을 만들 수 없어요',
        '밴드 대표자만 공연을 만들 수 있어요.',
      ),
      ConcertCreationFailureReason.posterUpload => (
        '포스터를 올리지 못했어요',
        '연결 상태를 확인하고 다시 시도하거나 다른 사진을 선택해 주세요.',
      ),
      ConcertCreationFailureReason.network => (
        '공연을 만들지 못했어요',
        '네트워크 상태를 확인하고 다시 시도해 주세요.',
      ),
      ConcertCreationFailureReason.rejected => (
        '공연을 만들지 못했어요',
        '잠시 후 다시 시도해 주세요.',
      ),
      ConcertCreationFailureReason.uncertain => (
        '공연이 만들어졌는지 확인하지 못했어요',
        '같은 공연이 두 번 만들어질 수 있어 이 화면에서는 다시 보내지 않아요.',
      ),
    };
    await showAppDialog(
      context,
      title: title,
      message: message,
      confirmLabel: '확인',
    );
    if (reason == ConcertCreationFailureReason.forbidden && mounted) {
      widget.onClose();
    }
  }

  static String _errorMessage(
    ConcertDraftField field,
    ConcertDraftError error,
  ) => switch ((field, error)) {
    (ConcertDraftField.title, ConcertDraftError.tooLong) =>
      '공연 제목은 ${ConcertDraft.titleMaxLength}자까지 입력할 수 있어요.',
    (ConcertDraftField.title, _) => '공연 제목을 입력해 주세요.',
    (ConcertDraftField.genres, ConcertDraftError.invalidCustomGenre) =>
      '장르 이름은 한글, 영문, 숫자 1~$customNameMaxLength자로 입력해 주세요.',
    (ConcertDraftField.genres, _) => '연주 장르를 하나 이상 골라 주세요.',
    (ConcertDraftField.performDate, ConcertDraftError.pastDate) =>
      '오늘이나 그 이후 날짜를 골라 주세요.',
    (ConcertDraftField.performDate, _) => '공연 날짜를 골라 주세요.',
    (ConcertDraftField.time, ConcertDraftError.timePair) =>
      '시작 시간과 종료 시간을 함께 선택해 주세요.',
    (ConcertDraftField.time, _) => '시작 시간과 종료 시간을 선택해 주세요.',
    (ConcertDraftField.recruitTeamCount, _) =>
      '모집 팀 수는 ${ConcertDraft.minRecruitTeamCount}팀 이상이어야 해요.',
    (ConcertDraftField.venue, ConcertDraftError.tooLong) =>
      '장소명은 ${ConcertVenue.nameMaxLength}자, 주소는 ${ConcertVenue.addressMaxLength}자까지 등록할 수 있어요.',
    (ConcertDraftField.venue, _) => '장소를 다시 선택해 주세요.',
    (ConcertDraftField.rentalFee, ConcertDraftError.invalidAmount) =>
      '대관비는 2,147,483,647원까지 숫자로 입력해 주세요.',
    (ConcertDraftField.rentalFee, _) => '대관비를 입력하거나 아직 미정이에요를 골라 주세요.',
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(concertCreationViewModelProvider);
    ref.listen(concertCreationViewModelProvider, _onStateChanged);
    final colors = context.colors;
    final textStyles = context.textStyles;
    final editable = !state.locked;
    final errors = state.errors;
    final checkGenres = errors.containsKey(ConcertDraftField.genres);
    final genreError = checkGenres
        ? ConcertDraft.validateGenres(_genres, _genreCustomName.text)
        : null;

    // 보내기를 막은 칸은 고치는 즉시 안내가 사라지게 지금 입력으로 다시 본다.
    ConcertDraftError? errorOf(ConcertDraftField field) => switch (field) {
      _ when !errors.containsKey(field) => null,
      ConcertDraftField.genres => genreError,
      ConcertDraftField.time =>
        _timeUndecided ? null : ConcertDraft.validateTime(_startTime, _endTime),
      ConcertDraftField.venue => ConcertDraft.validateVenue(_venue),
      ConcertDraftField.rentalFee when _rentalFeeUndecided => null,
      _ => errors[field],
    };
    Widget? errorText(ConcertDraftField field) {
      final error = errorOf(field);
      if (error == null) return null;

      return Semantics(
        liveRegion: true,
        child: Text(
          _errorMessage(field, error),
          style: textStyles.caption1Regular.copyWith(
            color: colors.statusDestructive,
          ),
        ),
      );
    }

    Widget section(ConcertDraftField field, Widget child) =>
        KeyedSubtree(key: _sectionKeys[field], child: child);
    final sections = <Widget>[
      ConcertPosterInput(
        enabled: editable,
        previewOnly: widget.hostBand.isFixture,
        photo: _poster,
        onSelected: (photo) => setState(() => _poster = photo),
      ),
      section(
        ConcertDraftField.title,
        AppFormSection(
          title: '공연 제목',
          required: true,
          children: [
            AppTextField(
              key: ConcertCreationView.titleKey,
              controller: _title,
              hintText: '예: 소음공장 합동공연',
              enabled: editable,
              invalid: errors.containsKey(ConcertDraftField.title),
              textInputAction: TextInputAction.done,
            ),
            ?errorText(ConcertDraftField.title),
          ],
        ),
      ),
      section(
        ConcertDraftField.genres,
        AppFormSection(
          title: '연주 장르',
          required: true,
          children: [
            AppChipGroup(
              labels: [for (final genre in ConcertGenre.values) genre.label],
              selectedIndexes: {for (final genre in _genres) genre.index},
              onTap: editable
                  ? (index) => setState(() {
                      final genre = ConcertGenre.values[index];
                      if (!_genres.remove(genre)) {
                        _genres.add(genre);
                      } else if (genre == ConcertGenre.etc) {
                        _genreCustomName.clear();
                      }
                    })
                  : null,
            ),
            if (_genres.contains(ConcertGenre.etc))
              AppTextField(
                key: ConcertCreationView.genreCustomNameKey,
                controller: _genreCustomName,
                hintText: '장르 이름을 입력해 주세요',
                textInputAction: TextInputAction.done,
                enabled: editable,
                invalid: genreError == ConcertDraftError.invalidCustomGenre,
                onChanged: checkGenres ? (_) => setState(() {}) : null,
              ),
            ?errorText(ConcertDraftField.genres),
          ],
        ),
      ),
      section(
        ConcertDraftField.performDate,
        AppFormSection(
          title: '공연 날짜',
          required: true,
          children: [
            AppTextField(
              key: ConcertCreationView.performDateKey,
              controller: _performDateLabel,
              hintText: '날짜를 골라 주세요',
              readOnly: true,
              onTap: editable ? _pickPerformDate : null,
              enabled: editable,
              invalid: errors.containsKey(ConcertDraftField.performDate),
              suffix: AppIcon(
                AppIcons.calendar,
                color: colors.labelAlternative,
              ),
            ),
            ?errorText(ConcertDraftField.performDate),
          ],
        ),
      ),
      section(
        ConcertDraftField.time,
        ConcertUndecidedSection(
          title: '공연 시간',
          checkboxKey: ConcertCreationView.timeUndecidedKey,
          undecided: _timeUndecided,
          onUndecided: editable
              ? (undecided) => setState(() => _timeUndecided = undecided)
              : null,
          children: [
            ConcertTimeFields(
              startKey: ConcertCreationView.startTimeKey,
              endKey: ConcertCreationView.endTimeKey,
              startTime: _startTime,
              endTime: _endTime,
              invalid: errorOf(ConcertDraftField.time) != null,
              onPick: editable && !_timeUndecided ? _pickTime : null,
            ),
            ?errorText(ConcertDraftField.time),
          ],
        ),
      ),
      section(
        ConcertDraftField.venue,
        ConcertUndecidedSection(
          title: '공연 장소',
          checkboxKey: ConcertCreationView.venueUndecidedKey,
          undecided: _venue == null,
          onUndecided: editable
              ? (undecided) {
                  if (undecided) {
                    _setVenue(null);
                  } else {
                    unawaited(_pickVenue());
                  }
                }
              : null,
          children: [
            ConcertVenueFields(
              placeKey: ConcertCreationView.venueKey,
              addressKey: ConcertCreationView.addressKey,
              place: _place,
              address: _address,
              onSearch: editable ? _pickVenue : null,
              placeInvalid: errorOf(ConcertDraftField.venue) != null,
            ),
            ?errorText(ConcertDraftField.venue),
          ],
        ),
      ),
      section(
        ConcertDraftField.rentalFee,
        ConcertUndecidedSection(
          title: '전체 대관비',
          checkboxKey: ConcertCreationView.rentalFeeUndecidedKey,
          undecided: _rentalFeeUndecided,
          onUndecided: editable
              ? (undecided) => setState(() => _rentalFeeUndecided = undecided)
              : null,
          children: [
            ConcertRentalFeeField(
              fieldKey: ConcertCreationView.rentalFeeKey,
              initialValue: _rentalFee,
              enabled: editable && !_rentalFeeUndecided,
              invalid: errorOf(ConcertDraftField.rentalFee) != null,
              onChanged: (value) => _rentalFee = value,
            ),
            ?errorText(ConcertDraftField.rentalFee),
          ],
        ),
      ),
      section(
        ConcertDraftField.recruitTeamCount,
        ConcertTeamCountField(
          count: _recruitTeamCount,
          description: '우리 팀 제외',
          onDecrement:
              editable && _recruitTeamCount > ConcertDraft.minRecruitTeamCount
              ? () => setState(() => _recruitTeamCount--)
              : null,
          onIncrement: editable
              ? () => setState(() => _recruitTeamCount++)
              : null,
          error: errorText(ConcertDraftField.recruitTeamCount),
        ),
      ),
    ];

    return PopScope(
      canPop: !state.submitting,
      child: Scaffold(
        backgroundColor: colors.backgroundNormal,
        appBar: AppTopBar(
          title: '합동 공연 만들기',
          leading: AppIconButton(
            icon: const AppIcon(AppIcons.close),
            tooltip: '닫기',
            onPressed: state.submitting ? null : widget.onClose,
          ),
        ),
        // 폼이 짧아 한 번에 그린다. 첫 오류 칸으로 옮길 때 화면 밖 칸도 찾을 수 있다.
        body: SafeArea(
          top: false,
          // 키보드가 본문을 줄일 때 만들기 버튼은 보이도록 두고 폼만 스크롤한다.
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  key: ConcertCreationView.formKey,
                  // iOS 숫자 키패드에는 닫기 키가 없어 폼을 끌면 키보드를 닫는다.
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x5,
                    AppSpacing.x2_5,
                    AppSpacing.x5,
                    AppSpacing.x6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x6,
                    children: sections,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x5,
                  AppSpacing.x2_5,
                  AppSpacing.x5,
                  AppSpacing.x2_5,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    key: ConcertCreationView.submitKey,
                    label: '공연 만들기',
                    loading: state.submitting,
                    onPressed: state.locked ? null : _submit,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
