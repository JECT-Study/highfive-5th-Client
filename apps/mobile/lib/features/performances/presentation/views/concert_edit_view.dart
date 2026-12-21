import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_time_sheet.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_stepper.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../../../shared/widgets/show/show_confirm_popup.dart';
import '../../../bands/models/band_rules.dart' show customNameMaxLength;
import '../../models/concert_access.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_edit_failure.dart';
import '../../models/concert_edit_form.dart';
import '../../models/concert_edit_genres.dart';
import '../../models/concert_genre_label.dart';
import '../../models/concert_management_failure.dart';
import '../../models/concert_status.dart';
import '../../models/concert_update.dart';
import '../../models/concert_venue.dart';
import '../providers/concert_detail_providers.dart';
import '../providers/concert_edit_providers.dart';
import '../providers/concert_management_providers.dart';
import '../providers/concert_poster_picker_provider.dart';
import '../view_models/concert_edit_view_model.dart';
import '../view_models/concert_management_view_model.dart';
import '../../../../shared/widgets/show/concert_date_sheet.dart';
import '../widgets/concert_delete_button.dart';
import '../widgets/concert_management_feedback.dart';
import '../widgets/concert_management_popup.dart';
import '../widgets/concert_poster_input.dart';

/// 다른 경로에 가려진 동안 끝난 저장 결과를 복귀 시 처리한다.
final concertEditRouteObserver = RouteObserver<ModalRoute<Object?>>();

/// 공연 기본 정보 수정 (Figma `공연정보수정` 2217:123929, 확인 팝업 2217:123996, 나가기 팝업 2217:124003).
///
/// 공용 [concertDetailProvider]의 상세(version·권한 포함)로 채운다. 공연 페이지가 이미 읽었으면 같은 값을
/// 그대로 쓰고, 경로로 바로 열면 경로의 공연 ID로 읽는다. 저장 성공 후 상세 갱신은 ViewModel이 한다.
class ConcertEditView extends ConsumerStatefulWidget {
  const ConcertEditView({
    super.key,
    required this.concertId,
    required this.onClose,
    required this.onSaved,
    this.onSearchVenue,
    required this.onDeleted,
  });

  final int concertId;

  /// 저장하지 않고 닫는다 (X·뒤로 가기·나가기, 공연 없음·권한 없음 안내 뒤).
  final VoidCallback onClose;

  final Future<ConcertVenue?> Function()? onSearchVenue;

  /// 저장을 마쳤다.
  final VoidCallback onSaved;

  final VoidCallback onDeleted;

  @override
  ConsumerState<ConcertEditView> createState() => _ConcertEditViewState();
}

class _ConcertEditViewState extends ConsumerState<ConcertEditView>
    with RouteAware {
  ModalRoute<Object?>? _route;
  ConcertEditState? _pending;
  _EditDraft? _draft;
  _DeleteRecovery? _recovery;
  bool _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<Object?>(context);
    if (route == _route) return;
    concertEditRouteObserver.unsubscribe(this);
    _route = route;
    if (route != null) concertEditRouteObserver.subscribe(this, route);
  }

  @override
  void didUpdateWidget(ConcertEditView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.concertId != widget.concertId) {
      _pending = null;
      _draft = null;
      _recovery = null;
    }
  }

  @override
  void dispose() {
    concertEditRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => _scheduleOutcome();

  void _scheduleOutcome() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !(_route?.isCurrent ?? true)) return;
      final pending = _pending;
      _pending = null;
      if (pending?.status == ConcertEditStatus.saved) {
        widget.onSaved();
      } else if (pending?.failure case final failure?) {
        _showFailure(context, failure);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final concertId = widget.concertId;
    final onClose = widget.onClose;
    final repository = ref.watch(concertRepositoryProvider);
    ref.listen(concertManagementRepositoryProvider, (previous, next) {
      if (previous != null && !identical(previous, next)) {
        _draft = null;
        _recovery = null;
        // 상세 저장소가 그대로일 때 남은 이전 오류만 다시 읽는다.
        // 실제 세션 교체는 ConcertSessionScope가 상세 저장소와 트리도 교체한다.
        if (identical(repository, ref.read(concertRepositoryProvider)) &&
            ref.read(concertDetailProvider(concertId)).hasError) {
          ref.invalidate(concertDetailProvider(concertId));
        }
      }
    });
    ref.listen(concertEditProvider(concertId), (previous, next) {
      if (next.status == ConcertEditStatus.saved) {
        if (previous?.status != ConcertEditStatus.saved) {
          _pending = next;
          _scheduleOutcome();
        }
        return;
      }
      final failure = next.failure;
      if (failure != null && !identical(failure, previous?.failure)) {
        _pending = next;
        _scheduleOutcome();
      }
    });
    ref.listen(concertManagementViewModelProvider(concertId), (previous, next) {
      final recovery = _recovery;
      if (recovery == null) return;
      if (!identical(
            recovery.command,
            ref.read(concertManagementViewModelProvider(concertId).notifier),
          ) ||
          !identical(recovery.draft, _draft) ||
          !identical(next.owner, recovery.owner) ||
          !next.deleting ||
          next.deleted) {
        _recovery = null;
        return;
      }
      if (next.failure != null) {
        // 사전 거절은 조회를 시작하지 않으므로 복구 수명을 열지 않는다.
        if (previous?.submitting != true) {
          _recovery = null;
        } else {
          recovery.failure = next.failure;
        }
      }
    });
    ref.listen(concertDetailProvider(concertId), (previous, next) {
      final recovery = _recovery;
      if (next.hasError) {
        if (recovery?.failure == ConcertManagementFailure.network &&
            next.error is NetworkException) {
          recovery!.hidden = true;
        } else {
          _draft = null;
          _recovery = null;
        }
      } else if (next.isLoading) {
        if (recovery?.failure == null) {
          _draft = null;
          _recovery = null;
        }
      } else if (next.hasValue) {
        // 빌드보다 빠른 동일 값 응답도 여기서 복구를 끝낸다.
        _recovery = null;
      }
    });
    final session = ref.watch(concertManagementRepositoryProvider);
    final draft = _draft;
    if (draft != null &&
        (!identical(draft.repository, repository) ||
            !identical(draft.session, session))) {
      _draft = null;
      _recovery = null;
    }
    Widget form(ConcertDetail detail) {
      final error = detail.status == ConcertStatus.ended
          ? const ConcertEditFailure(ConcertEditFailureReason.ended)
          : !session.active || !ConcertAccess(detail).canEdit
          ? const ApiException(statusCode: 403, code: 'AUTH_005')
          : null;
      if (error != null) {
        _draft = null;
        _recovery = null;
        return _Frame(
          onClose: onClose,
          interceptBack: true,
          body: _LoadError(error: error, onClose: onClose, onRetry: onClose),
        );
      }
      // 권한·멤버십·버전 변경은 컨트롤러까지 새로 만들어 이전 초안을 폐기한다.
      final draft = _draft?.matches(detail) == true
          ? _draft!
          : _EditDraft(detail, repository, session);
      _draft = draft;
      return _EditForm(
        key: ObjectKey(draft),
        draft: draft,
        isCurrent: () => identical(_draft, draft),
        detail: detail,
        onSearchVenue: widget.onSearchVenue,
        onClose: onClose,
        onDelete: (owner, command) {
          _recovery = _DeleteRecovery(draft, owner, command);
        },
      );
    }

    final current = ref.watch(concertDetailProvider(concertId));
    final content = current.when(
      skipLoadingOnRefresh: false,
      data: form,
      error: (error, _) {
        return _Frame(
          onClose: onClose,
          interceptBack: true,
          body: _LoadError(
            error: error,
            onRetry: () => ref.invalidate(concertDetailProvider(concertId)),
            onClose: onClose,
          ),
        );
      },
      loading: () {
        final recovery = _recovery;
        if (recovery?.failure != null &&
            !recovery!.hidden &&
            !current.hasError) {
          return form(recovery.draft.form.source);
        }
        return _Frame(
          onClose: onClose,
          interceptBack: true,
          body: const LoadingView(),
        );
      },
    );
    return ConcertManagementFeedback(
      key: ValueKey(concertId),
      concertId: concertId,
      onDeleted: widget.onDeleted,
      onUnavailable: onClose,
      child: content,
    );
  }

  /// 입력칸에 보일 수 없는 실패를 알린다. 공연이 없거나 권한이 없으면 안내 뒤 이전 화면으로 간다.
  void _showFailure(BuildContext context, ConcertEditFailure failure) {
    final notice = switch (failure.reason) {
      // 입력칸 아래에 보인다 (_EditForm).
      ConcertEditFailureReason.invalid when failure.issues.isNotEmpty => null,
      ConcertEditFailureReason.invalid => (
        title: '입력한 내용을 저장하지 못했어요',
        message: '입력값을 확인하고 다시 시도해 주세요.',
        leave: false,
      ),
      ConcertEditFailureReason.conflict => (
        title: '다른 멤버가 먼저 수정했어요',
        message: '최신 공연 정보를 다시 불러올게요. 확인한 뒤 다시 수정해 주세요.',
        leave: false,
      ),
      ConcertEditFailureReason.missing => (
        title: '공연을 찾을 수 없어요',
        message: '삭제되었거나 볼 수 없는 공연이에요.',
        leave: true,
      ),
      // 상세를 다시 읽으면 종료 안내와 복귀 버튼을 표시한다.
      ConcertEditFailureReason.ended => null,
      ConcertEditFailureReason.forbidden => (
        title: '공연 정보를 수정할 수 없어요',
        message: '참여 팀 멤버만 공연 정보를 수정할 수 있어요.',
        leave: true,
      ),
      ConcertEditFailureReason.unconfirmed => (
        title: '저장 결과를 확인하지 못했어요',
        message: '네트워크 상태를 확인한 뒤 저장 결과를 다시 확인해 주세요.',
        leave: false,
      ),
      ConcertEditFailureReason.posterUpload => (
        title: '포스터를 올리지 못했어요',
        message: '연결 상태를 확인하고 다시 시도하거나 다른 사진을 선택해 주세요.',
        leave: false,
      ),
      ConcertEditFailureReason.failed => (
        title: '공연 정보를 저장하지 못했어요',
        message: '잠시 후 다시 시도해 주세요.',
        leave: false,
      ),
    };
    if (notice == null) return;
    showAppDialog(
      context,
      title: notice.title,
      message: notice.message,
      confirmLabel: notice.leave ? '이전 화면으로' : '확인',
    ).then((_) {
      if (notice.leave && context.mounted) {
        _whenCurrent(context, widget.onClose);
      }
    });
  }
}

/// 늦게 끝난 저장·안내가 이 화면 위에 쌓인 다른 화면을 닫지 않게, 이 화면이 맨 위일 때만 움직인다.
void _whenCurrent(BuildContext context, VoidCallback action) {
  if (context.mounted && (ModalRoute.of(context)?.isCurrent ?? true)) action();
}

/// 상단 바(X·제목)와 본문, 아래 고정 영역.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.onClose,
    required this.body,
    this.bottom,
    this.interceptBack = false,
  });

  final VoidCallback? onClose;
  final Widget body;
  final Widget? bottom;
  final bool interceptBack;

  @override
  Widget build(BuildContext context) {
    final bottom = this.bottom;
    return PopScope(
      canPop: !interceptBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && interceptBack) onClose?.call();
      },
      child: Scaffold(
        backgroundColor: context.colors.backgroundNormal,
        appBar: AppTopBar(
          title: '공연 정보 수정',
          leading: AppIconButton(
            key: const ValueKey('concertEdit_close'),
            icon: const AppIcon(AppIcons.close),
            tooltip: '닫기',
            onPressed: onClose,
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(child: body),
              if (bottom != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x5,
                    AppSpacing.x3,
                    AppSpacing.x5,
                    AppSpacing.x5,
                  ),
                  child: bottom,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 상세를 읽지 못했을 때. 공연이 없거나 참여 팀 멤버가 아니면 다시 시도해도 같아서 이전 화면으로 보낸다.
class _LoadError extends StatelessWidget {
  const _LoadError({
    required this.error,
    required this.onRetry,
    required this.onClose,
  });

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final (title, message, action, onPressed) = switch (error) {
      ConcertEditFailure(reason: ConcertEditFailureReason.ended) => (
        '공연이 끝났어요',
        '지난 공연은 정보를 수정할 수 없어요. 기록으로 남아요.',
        '이전 화면으로',
        onClose,
      ),
      ApiException(code: 'CONCERT_001') => (
        '공연을 찾을 수 없어요',
        '삭제되었거나 볼 수 없는 공연이에요.',
        '이전 화면으로',
        onClose,
      ),
      ApiException(code: 'AUTH_005') => (
        '공연 정보를 수정할 수 없어요',
        '참여 팀 멤버만 공연 정보를 수정할 수 있어요.',
        '이전 화면으로',
        onClose,
      ),
      _ => ('공연 정보를 불러오지 못했어요', '네트워크 상태를 확인하고 다시 시도해 주세요.', '다시 시도', onRetry),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.x2,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: textStyles.title1Bold.copyWith(color: colors.labelNormal),
            ),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textStyles.body1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
            const SizedBox(height: AppSpacing.x3),
            AppButton(
              key: const ValueKey('concertEdit_loadAction'),
              label: action,
              size: AppButtonSize.medium,
              variant: AppButtonVariant.weak,
              onPressed: onPressed,
            ),
          ],
        ),
      ),
    );
  }
}

/// 컨트롤러와 분리한 화면 수명의 초안. 오류 화면에서는 보관만 하고 재조회 권한을 다시 확인한다.
class _EditDraft {
  _EditDraft(ConcertDetail detail, this.repository, this.session)
    : form = ConcertEditForm(detail);

  final Object repository;
  final Object session;
  final ConcertEditForm form;
  PickedPhoto? poster;

  bool matches(ConcertDetail detail) {
    final source = form.source;
    return source.concertId == detail.concertId &&
        source.version == detail.version &&
        source.status == detail.status &&
        source.hostBandId == detail.hostBandId &&
        source.myPermissions == detail.myPermissions &&
        listEquals(source.myBandIds, detail.myBandIds);
  }
}

/// 현재 폼이 확정한 삭제 명령과 그 실패 뒤 조회에만 속한다.
class _DeleteRecovery {
  _DeleteRecovery(this.draft, this.owner, this.command);

  final _EditDraft draft;
  final Object owner;
  final ConcertManagementViewModel command;
  ConcertManagementFailure? failure;
  bool hidden = false;
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({
    super.key,
    required this.draft,
    required this.isCurrent,
    required this.detail,
    this.onSearchVenue,
    required this.onClose,
    required this.onDelete,
  });

  final ConcertDetail detail;
  final _EditDraft draft;
  final bool Function() isCurrent;
  final Future<ConcertVenue?> Function()? onSearchVenue;
  final VoidCallback onClose;
  final void Function(Object, ConcertManagementViewModel) onDelete;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  ConcertEditForm get _form => widget.draft.form;
  PickedPhoto? get _poster => widget.draft.poster;
  set _poster(PickedPhoto? value) => widget.draft.poster = value;

  bool get _posterChanged =>
      _poster != null &&
      !ref.read(concertPosterPreviewOnlyProvider(_concertId));

  bool get _hasChanges => _posterChanged || _form.isDirty;
  late final _title = TextEditingController(text: _form.title);
  late final _genreCustomName = TextEditingController(
    text: _form.genreCustomName,
  );
  late final _date = TextEditingController(text: _dateText);
  late final _place = TextEditingController(text: _form.place);
  late final _address = TextEditingController(text: _form.address);
  late final _rentalFee = TextEditingController(text: _commas(_form.rentalFee));
  final _rentalFeeFocus = FocusNode();

  /// 고를 수 있는 장르. 목록에 없는 기존 장르도 지우지 않도록 뒤에 붙인다.
  late final _genreOptions = [
    ...concertGenres,
    for (final code in widget.detail.genres)
      if (!concertGenres.any((genre) => genre.code == code))
        (code: code, name: code),
  ];

  var _issues = <ConcertEditField, ConcertEditIssue>{};
  var _serverReasons = <ConcertEditField, String>{};

  /// 확인 팝업이나 달력이 열려 있다. 연타로 두 번 열지 않는다.
  bool _busy = false;

  /// 나가기로 정했다. 뒤로 가기를 더 막지 않는다.
  bool _leaving = false;
  bool _searchingVenue = false;

  int get _concertId => widget.detail.concertId;

  String get _dateText => switch (_form.performDate) {
    final date? => concertDateLabel(date),
    null => '',
  };

  @override
  void initState() {
    super.initState();
    _rentalFeeFocus.addListener(_formatRentalFee);
  }

  @override
  void dispose() {
    _rentalFeeFocus.removeListener(_formatRentalFee);
    _rentalFeeFocus.dispose();
    for (final controller in [
      _title,
      _genreCustomName,
      _date,
      _place,
      _address,
      _rentalFee,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// 값을 바꾸고, 그 칸에 떠 있던 오류를 지운다.
  void _edit(ConcertEditField field, VoidCallback change) => setState(() {
    change();
    _issues.remove(field);
    _serverReasons.remove(field);
  });

  void _toggleGenre(String code) => _edit(ConcertEditField.genres, () {
    if (!_form.genres.remove(code)) _form.genres.add(code);
    if (!_form.customGenreSelected) {
      _form.genreCustomName = '';
      _genreCustomName.clear();
      _issues.remove(ConcertEditField.genreCustomName);
      _serverReasons.remove(ConcertEditField.genreCustomName);
    }
  });

  Future<void> _pickTime({required bool start}) async {
    if (_busy || _form.timeUndecided) return;
    final value = start ? _form.startTime : _form.endTime;
    final base = !start && value.isEmpty ? _form.startTime : value;
    final parsed = DateTime.tryParse('2000-01-01T$base');
    final initial = parsed == null
        ? const TimeOfDay(hour: 18, minute: 0)
        : TimeOfDay.fromDateTime(parsed);
    _busy = true;
    try {
      final picked = await showAppTimeSheet(
        context,
        title: start ? '공연 시작 시간' : '공연 종료 시간',
        initialTime: initial,
      );
      if (picked == null || !mounted || _form.timeUndecided) return;
      _edit(ConcertEditField.time, () {
        if (start) {
          _form.startTime = appTimeLabel(picked);
        } else {
          _form.endTime = appTimeLabel(picked);
        }
      });
    } finally {
      _busy = false;
    }
  }

  Future<void> _pickDate() async {
    if (_busy) return;
    _busy = true;
    final picked = await showConcertDateSheet(
      context,
      initialDate: _form.performDate,
      originalDate: widget.detail.performDate,
      today: ref.read(concertEditTodayProvider)(),
    );
    _busy = false;
    if (picked == null || !mounted) return;
    _edit(ConcertEditField.performDate, () {
      _form.performDate = picked;
      _date.text = _dateText;
    });
  }

  /// 입력 중에는 숫자 원문, 포커스를 잃으면 천 단위 쉼표를 보인다.
  void _formatRentalFee() {
    final text = _rentalFee.text;
    if (!RegExp(r'^(\d*|\d{1,3}(,\d{3})+)$').hasMatch(text)) return;
    final digits = text.replaceAll(',', '');
    final formatted = _rentalFeeFocus.hasFocus ? digits : _commas(digits);
    if (formatted == text) return;
    final cursor = _rentalFeeFocus.hasFocus
        ? text
              .substring(
                0,
                _rentalFee.selection.extentOffset.clamp(0, text.length),
              )
              .replaceAll(',', '')
              .length
        : formatted.length;
    _rentalFee.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  /// 소수점·부호는 지우지 않는다. 정상 천 단위 쉼표만 숫자 원문으로 해석한다.
  void _changeRentalFee(String text) {
    if (!RegExp(r'^(\d*|\d{1,3}(,\d{3})+)$').hasMatch(text)) {
      _edit(ConcertEditField.rentalFee, () => _form.rentalFee = text);
      return;
    }
    final digits = text.replaceAll(',', '');
    final formatted = _rentalFeeFocus.hasFocus ? digits : _commas(digits);
    if (formatted != text) {
      _rentalFee.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    _edit(ConcertEditField.rentalFee, () => _form.rentalFee = digits);
  }

  /// 시간과 대관비는 미정으로 바꿔도 적어 둔 값을 남겨, 해제하면 그대로 돌아온다.
  void _undecided(ConcertEditField field, bool value) {
    FocusManager.instance.primaryFocus?.unfocus();
    _edit(field, () {
      switch (field) {
        case ConcertEditField.time:
          _form.timeUndecided = value;
        case ConcertEditField.rentalFee:
          _form.rentalFeeUndecided = value;
        case _:
          break;
      }
    });
  }

  void _setVenue(ConcertVenue? venue) {
    _edit(ConcertEditField.place, () {
      _form.selectVenue(venue);
      _place.text = _form.place;
      _address.text = _form.address;
      _issues.remove(ConcertEditField.address);
      _serverReasons.remove(ConcertEditField.address);
    });
  }

  Future<void> _pickVenue() async {
    final search = widget.onSearchVenue;
    if (search == null || _searchingVenue || _busy) return;
    _searchingVenue = true;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final venue = await search();
      if (!mounted ||
          venue == null ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      _setVenue(venue);
    } finally {
      _searchingVenue = false;
    }
  }

  Future<void> _submit() async {
    if (!_canAct) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (ref.read(concertEditProvider(_concertId)).status ==
        ConcertEditStatus.unconfirmed) {
      await ref.read(concertEditProvider(_concertId).notifier).recheck();
      return;
    }
    final issues = _form.validate(today: ref.read(concertEditTodayProvider)());
    setState(() {
      _issues = issues;
      _serverReasons = {};
    });
    if (issues.isNotEmpty) return;
    final changes = _form.changedFields();
    // 공백만 지운 경우처럼 실제로 바뀐 값이 없으면 보낼 것이 없다.
    if (changes.isEmpty && !_posterChanged) return _leave();
    final before = ConcertUpdate.fromDetail(widget.detail);
    final update = _form.toUpdate();
    setState(() => _busy = true);
    final confirmed = await showConcertManagementPopup(
      context,
      ref,
      ShowConfirmPopup(
        title: '공연 정보를 수정할까요?',
        message: '공연 정보와 모집 공고에 반영돼요.',
        details: [
          if (_posterChanged) (label: '공연 포스터', value: '선택한 사진으로 변경'),
          for (final field in changes) _changeRow(field, before, update),
        ],
        warning: '티켓 신청 페이지에는 반영되지 않아요.',
        cancelLabel: '취소',
        confirmLabel: '수정하기',
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!confirmed || !_canAct) return;
    await ref
        .read(concertEditProvider(_concertId).notifier)
        .save(update, poster: _poster);
  }

  /// 같은 프레임에 잡힌 이전 콜백도 확인창·저장·삭제를 교차 실행하지 못한다.
  bool get _canAct {
    if (!mounted ||
        !widget.isCurrent() ||
        _busy ||
        _leaving ||
        ModalRoute.isCurrentOf(context) != true) {
      return false;
    }
    final current = ref.read(concertDetailProvider(_concertId));
    final detail = current.asData?.value;
    final session = ref.read(concertManagementRepositoryProvider);
    if (current.isLoading ||
        current.hasError ||
        detail == null ||
        !widget.draft.matches(detail) ||
        !identical(
          widget.draft.repository,
          ref.read(concertRepositoryProvider),
        ) ||
        !identical(widget.draft.session, session) ||
        !session.active) {
      return false;
    }
    final status = ref.read(concertEditProvider(_concertId)).status;
    final management = ref.read(concertManagementViewModelProvider(_concertId));
    return !management.submitting &&
        !management.deleted &&
        (status == ConcertEditStatus.editing ||
            status == ConcertEditStatus.unconfirmed);
  }

  Future<void> _delete() async {
    if (!_canAct ||
        ref.read(concertEditProvider(_concertId)).status !=
            ConcertEditStatus.editing ||
        !ConcertAccess(widget.detail).canManage ||
        ref
            .read(concertManagementRepositoryProvider)
            .usesLocalManagement(_concertId)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final owner = ConcertManagementFeedback.ownerOf(context);
    setState(() => _busy = true);
    final confirmed = await showConcertManagementPopup(
      context,
      ref,
      const ShowConfirmPopup(
        title: '공연을 삭제할까요?',
        message: '삭제하면 모든 참여 팀의 공연 목록에서 사라져요.',
        notice: '다른 참여 멤버에게 공연 삭제 알림을 보내요.',
        cancelLabel: '취소',
        confirmLabel: '삭제하기',
        destructive: true,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!confirmed || !_canAct) return;
    final command = ref.read(
      concertManagementViewModelProvider(_concertId).notifier,
    );
    widget.onDelete(owner, command);
    await command.deleteConcert(owner: owner);
  }

  Future<void> _close() async {
    if (!_canAct) return;
    final unresolved =
        ref.read(concertEditProvider(_concertId)).status ==
        ConcertEditStatus.unconfirmed;
    if (unresolved || _hasChanges) {
      _busy = true;
      final leave = await showShowConfirmPopup(
        context,
        title: unresolved ? '저장 결과 확인을 그만할까요?' : '수정을 그만할까요?',
        message: unresolved
            ? '저장 결과를 아직 확인하지 못했어요. 화면을 나가도 저장이 완료될 수 있어요.'
            : '지금까지 수정한 내용은 저장되지 않아요.',
        cancelLabel: unresolved ? '계속 확인' : '계속 수정',
        confirmLabel: '나가기',
      );
      _busy = false;
      if (!leave || !mounted) return;
    }
    _leave();
  }

  void _leave() {
    setState(() => _leaving = true);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(concertEditProvider(_concertId), (previous, next) {
      final failure = next.failure;
      if (failure == null ||
          identical(failure, previous?.failure) ||
          failure.reason != ConcertEditFailureReason.invalid) {
        return;
      }
      setState(() {
        _issues = Map.of(failure.issues);
        _serverReasons = Map.of(failure.serverReasons);
      });
    });
    final status = ref.watch(concertEditProvider(_concertId)).status;
    // 저장 중·저장 후에는 입력과 닫기를 막는다. 닫으면 저장 결과를 화면에 반영할 수 없다.
    final managing = ref.watch(
      concertManagementViewModelProvider(_concertId)
          .select((state) => state.submitting || state.deleted),
    );
    final refreshing = ref.watch(concertDetailProvider(_concertId)).isLoading;
    final locked =
        status != ConcertEditStatus.editing || managing || _busy || refreshing;
    final colors = context.colors;
    final textStyles = context.textStyles;
    final detail = widget.detail;
    final canChangeTeams = !locked && detail.myPermissions.isHostLeader;
    final canPickVenue = !locked && widget.onSearchVenue != null;

    final sections = <Widget>[
      const AppNotice(
        message: '수정한 공연 정보는 모집 공고에도 반영돼요. 티켓 신청 페이지에는 반영되지 않아요.',
      ),
      ConcertPosterInput(
        existingUrl: detail.posterImageUrl,
        previewOnly: ref.watch(concertPosterPreviewOnlyProvider(_concertId)),
        photo: _poster,
        enabled: !locked,
        onSelected: (photo) => setState(() => _poster = photo),
      ),
      AppFormSection(
        title: '공연 제목',
        required: true,
        children: [
          AppTextField(
            key: const ValueKey('concertEdit_title'),
            controller: _title,
            enabled: !locked,
            invalid: _issues.containsKey(ConcertEditField.title),
            hintText: '공연 제목을 입력해 주세요',
            onChanged: (value) =>
                _edit(ConcertEditField.title, () => _form.title = value),
          ),
          ?_error(ConcertEditField.title),
        ],
      ),
      AppFormSection(
        title: '연주 장르',
        required: true,
        children: [
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            children: [
              for (final genre in _genreOptions)
                AppChip(
                  key: ValueKey('concertEdit_genre_${genre.code}'),
                  label: genre.name,
                  selected: _form.genres.contains(genre.code),
                  onTap: locked ? null : () => _toggleGenre(genre.code),
                ),
            ],
          ),
          ?_error(ConcertEditField.genres),
          if (_form.customGenreSelected) ...[
            AppTextField(
              key: const ValueKey('concertEdit_genreCustomName'),
              controller: _genreCustomName,
              hintText: '장르 이름을 입력해 주세요',
              textInputAction: TextInputAction.done,
              enabled: !locked,
              invalid: _issues.containsKey(ConcertEditField.genreCustomName),
              onChanged: (value) => _edit(
                ConcertEditField.genreCustomName,
                () => _form.genreCustomName = value,
              ),
            ),
            ?_error(ConcertEditField.genreCustomName),
          ],
        ],
      ),
      AppFormSection(
        title: '공연 날짜',
        required: true,
        children: [
          AppTextField(
            key: const ValueKey('concertEdit_performDate'),
            controller: _date,
            readOnly: true,
            enabled: !locked,
            invalid: _issues.containsKey(ConcertEditField.performDate),
            hintText: '날짜를 골라 주세요',
            onTap: _pickDate,
            suffix: AppIcon(AppIcons.calendar, color: colors.labelAlternative),
          ),
          ?_error(ConcertEditField.performDate),
        ],
      ),
      _UndecidedSection(
        title: '공연 시간',
        undecided: _form.timeUndecided,
        onUndecided: locked
            ? null
            : (value) => _undecided(ConcertEditField.time, value),
        children: [
          Row(
            children: [
              Expanded(
                child: AppDropdown(
                  key: const ValueKey('concertEdit_startTime'),
                  filled: true,
                  invalid: _issues.containsKey(ConcertEditField.time),
                  value: _form.startTime.isEmpty ? null : _form.startTime,
                  hintText: '시작',
                  onTap: locked || _form.timeUndecided
                      ? null
                      : () => _pickTime(start: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.x1_5,
                ),
                child: Text(
                  '~',
                  style: textStyles.body1Regular.copyWith(
                    color: colors.labelNormal,
                  ),
                ),
              ),
              Expanded(
                child: AppDropdown(
                  key: const ValueKey('concertEdit_endTime'),
                  filled: true,
                  invalid: _issues.containsKey(ConcertEditField.time),
                  value: _form.endTime.isEmpty ? null : _form.endTime,
                  hintText: '종료',
                  onTap: locked || _form.timeUndecided
                      ? null
                      : () => _pickTime(start: false),
                ),
              ),
            ],
          ),
          ?_error(ConcertEditField.time),
        ],
      ),
      _UndecidedSection(
        title: '공연 장소',
        undecided: _form.placeUndecided,
        onUndecided: canPickVenue
            ? (undecided) async {
                if (undecided) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  _setVenue(null);
                } else {
                  await _pickVenue();
                }
              }
            : null,
        children: [
          if (widget.onSearchVenue != null)
            AppButton(
              key: const ValueKey('concertEdit_venueSearch'),
              label: '지도에서 공연장 찾기',
              size: AppButtonSize.medium,
              variant: AppButtonVariant.weak,
              onPressed: canPickVenue ? _pickVenue : null,
            ),
          AppTextField(
            key: const ValueKey('concertEdit_place'),
            controller: _place,
            enabled: canPickVenue,
            readOnly: true,
            onTap: canPickVenue ? _pickVenue : null,
            invalid: _issues.containsKey(ConcertEditField.place),
            hintText: '공연 장소를 검색해 주세요',
          ),
          ?_error(ConcertEditField.place),
          AppTextField(
            key: const ValueKey('concertEdit_address'),
            controller: _address,
            enabled: canPickVenue,
            readOnly: true,
            onTap: canPickVenue ? _pickVenue : null,
            invalid: _issues.containsKey(ConcertEditField.address),
            hintText: '장소를 선택하면 주소가 표시돼요',
          ),
          ?_error(ConcertEditField.address),
        ],
      ),
      _UndecidedSection(
        title: '전체 대관비',
        undecided: _form.rentalFeeUndecided,
        onUndecided: locked
            ? null
            : (value) => _undecided(ConcertEditField.rentalFee, value),
        children: [
          AppTextField(
            key: const ValueKey('concertEdit_rentalFee'),
            controller: _rentalFee,
            focusNode: _rentalFeeFocus,
            enabled: !locked && !_form.rentalFeeUndecided,
            invalid: _issues.containsKey(ConcertEditField.rentalFee),
            hintText: '0',
            keyboardType: TextInputType.number,
            suffix: Text(
              '원',
              style: textStyles.body1Regular.copyWith(
                color: colors.labelNormal,
              ),
            ),
            onChanged: _changeRentalFee,
          ),
          ?_error(ConcertEditField.rentalFee),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.x1,
                  children: [
                    Text(
                      '모집 팀 수',
                      style: textStyles.title2SemiBold.copyWith(
                        color: colors.labelNormal,
                      ),
                    ),
                    Text(
                      '우리 팀 제외 / 대표자만 바꿀 수 있어요',
                      style: textStyles.caption1Regular.copyWith(
                        color: colors.labelAlternative,
                      ),
                    ),
                  ],
                ),
              ),
              AppStepper(
                key: const ValueKey('concertEdit_recruitTeamCount'),
                valueLabel: '${_form.recruitTeamCount}팀',
                // 화면 노출 기준은 주최 대표자 여부. 최종 판단은 서버가 한다.
                onDecrement:
                    canChangeTeams &&
                        _form.recruitTeamCount > _form.minRecruitTeamCount
                    ? () => _edit(
                        ConcertEditField.recruitTeamCount,
                        () => _form.recruitTeamCount--,
                      )
                    : null,
                onIncrement:
                    canChangeTeams &&
                        _form.recruitTeamCount < ConcertEditForm.maxInteger
                    ? () => _edit(
                        ConcertEditField.recruitTeamCount,
                        () => _form.recruitTeamCount++,
                      )
                    : null,
              ),
            ],
          ),
          ?_error(ConcertEditField.recruitTeamCount),
        ],
      ),
    ];

    return PopScope(
      canPop: _leaving || status == ConcertEditStatus.saved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop &&
            !managing &&
            (status == ConcertEditStatus.editing ||
                status == ConcertEditStatus.unconfirmed)) {
          _close();
        }
      },
      child: _Frame(
        onClose:
            managing ||
                status == ConcertEditStatus.saving ||
                status == ConcertEditStatus.saved
            ? null
            : _close,
        body: ListView.separated(
          key: const ValueKey('concertEdit_scroll'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x2_5,
            AppSpacing.x5,
            AppSpacing.x6,
          ),
          itemCount: sections.length,
          itemBuilder: (context, index) => sections[index],
          separatorBuilder: (context, index) =>
              const SizedBox(height: AppSpacing.x6),
        ),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton(
              key: const ValueKey('concertEdit_save'),
              label: status == ConcertEditStatus.unconfirmed
                  ? '저장 결과 확인'
                  : '수정 완료',
              loading: status == ConcertEditStatus.saving,
              onPressed:
                  !_busy &&
                      !managing &&
                      (status == ConcertEditStatus.unconfirmed ||
                          (!locked && _hasChanges))
                  ? _submit
                  : null,
            ),
            if (ConcertAccess(detail).canManage &&
                !ref
                    .watch(concertManagementRepositoryProvider)
                    .usesLocalManagement(_concertId))
              ConcertDeleteButton(onPressed: locked ? null : _delete),
          ],
        ),
      ),
    );
  }

  Widget? _error(ConcertEditField field) {
    final issue = _issues[field];
    if (issue == null) return null;
    return Text(
      _serverReasons[field] ?? _issueText(field, issue),
      key: ValueKey('concertEdit_${field.name}_error'),
      style: context.textStyles.caption1Regular.copyWith(
        color: context.colors.statusDestructive,
      ),
    );
  }
}

/// Figma `공연정보수정`의 시간·장소·대관비 칸: 제목 오른쪽에 "아직 미정이에요" 체크가 있는 FormSection.
/// 공통 [AppFormSection]에는 제목 옆 자리가 없어, 같은 글자 스타일·간격으로 머리줄만 따로 만든다.
class _UndecidedSection extends StatelessWidget {
  const _UndecidedSection({
    required this.title,
    required this.undecided,
    required this.onUndecided,
    required this.children,
  });

  final String title;
  final bool undecided;
  final ValueChanged<bool>? onUndecided;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onUndecided = this.onUndecided;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: textStyles.title2SemiBold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
            // 글자를 눌러도 체크가 바뀌게 한다. 읽는 이름은 체크박스에 둔다.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onUndecided == null ? null : () => onUndecided(!undecided),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppCheckbox(
                    key: ValueKey('concertEdit_undecided_$title'),
                    checked: undecided,
                    onChanged: onUndecided,
                    semanticLabel: '$title 아직 미정이에요',
                  ),
                  ExcludeSemantics(
                    child: Text(
                      '아직 미정이에요',
                      style: textStyles.body1Regular.copyWith(
                        color: colors.labelAlternative,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ...children,
      ],
    );
  }
}

/// 확인 팝업의 한 줄: `이름 · 전 → 후`. 비어 있는 값은 미정으로 보인다.
QrListCardRow _changeRow(
  ConcertEditField field,
  ConcertUpdate before,
  ConcertUpdate after,
) {
  final showYear = switch ((before.performDate, after.performDate)) {
    (final String oldDate, final String newDate) =>
      oldDate.substring(0, 4) != newDate.substring(0, 4),
    _ => false,
  };
  String change(String? Function(ConcertUpdate) value) =>
      '${value(before) ?? '미정'} → ${value(after) ?? '미정'}';
  String? time(String? value) =>
      value == null || value.length < 5 ? value : value.substring(0, 5);
  return switch (field) {
    ConcertEditField.title => (
      label: '공연 제목',
      value: change((update) => update.title),
    ),
    ConcertEditField.genres || ConcertEditField.genreCustomName => (
      label: '연주 장르',
      value: change(
        (update) => [
          for (final code in update.genres)
            concertGenreLabel(code, genreCustomName: update.genreCustomName) ??
                code,
        ].join(', '),
      ),
    ),
    ConcertEditField.performDate => (
      label: '공연 날짜',
      value: change(
        (update) => switch (update.performDate) {
          final date? =>
            showYear ? concertDateLabel(date) : concertShortDateLabel(date),
          null => null,
        },
      ),
    ),
    ConcertEditField.time => (
      label: '공연 시간',
      value: change(
        (update) => update.startTime == null || update.endTime == null
            ? null
            : '${time(update.startTime)} ~ ${time(update.endTime)}',
      ),
    ),
    ConcertEditField.place => (
      label: '공연 장소',
      value: before.place == after.place
          ? '공연장 위치 정보 변경'
          : change((update) => update.place),
    ),
    ConcertEditField.address => (
      label: '공연 주소',
      value: change((update) => update.address),
    ),
    ConcertEditField.rentalFee => (
      label: '전체 대관비',
      value: change(
        (update) => switch (update.rentalFee) {
          final fee? => '${_commas('$fee')}원',
          null => null,
        },
      ),
    ),
    ConcertEditField.recruitTeamCount => (
      label: '모집 팀 수',
      value: change((update) => '${update.recruitTeamCount}팀'),
    ),
  };
}

/// 숫자 글자를 세 자리마다 쉼표로 나눈다.
String _commas(String digits) {
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

/// 입력칸 아래 오류 문구 (명세 1.3 "에러"의 앱 처리).
String _issueText(ConcertEditField field, ConcertEditIssue issue) => switch ((
  field,
  issue,
)) {
  (ConcertEditField.title, ConcertEditIssue.empty) => '공연 제목을 입력해 주세요.',
  (ConcertEditField.title, ConcertEditIssue.tooLong) =>
    '공연 제목은 30자까지 입력할 수 있어요.',
  (ConcertEditField.genres, ConcertEditIssue.empty) => '연주 장르를 하나 이상 골라 주세요.',
  (_, ConcertEditIssue.customNameFormat) =>
    '장르 이름은 한글, 영문, 숫자 1~$customNameMaxLength자로 입력해 주세요.',
  (_, ConcertEditIssue.pastDate) => '오늘 이후 날짜를 골라 주세요.',
  (_, ConcertEditIssue.beforeRecruitDeadline) => '모집 공고 마감일보다 이른 날짜는 고를 수 없어요.',
  (ConcertEditField.time, ConcertEditIssue.empty) => '시작 시간과 종료 시간을 선택해 주세요.',
  (_, ConcertEditIssue.timePair) => '시작 시간과 종료 시간을 함께 선택해 주세요.',
  (_, ConcertEditIssue.timeFormat) => '시간을 다시 선택해 주세요.',
  (ConcertEditField.place, ConcertEditIssue.empty) => '공연 장소를 검색해 선택해 주세요.',
  (ConcertEditField.place, ConcertEditIssue.tooLong) =>
    '장소명은 100자까지 등록할 수 있어요.',
  (ConcertEditField.address, ConcertEditIssue.tooLong) =>
    '주소는 200자까지 등록할 수 있어요.',
  (ConcertEditField.rentalFee, ConcertEditIssue.empty) => '전체 대관비를 입력해 주세요.',
  (_, ConcertEditIssue.rentalFeeFormat) => '대관비는 2,147,483,647원까지 숫자로 입력해 주세요.',
  (_, ConcertEditIssue.belowJoinedTeams) => '이미 합류한 팀 수보다 적게 줄일 수 없어요.',
  _ => '입력값을 확인해 주세요.',
};
