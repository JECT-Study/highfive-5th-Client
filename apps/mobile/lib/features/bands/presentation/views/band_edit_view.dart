import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/keyboard_layout.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_failure.dart';
import '../../models/band_options.dart';
import '../../models/band_rules.dart';
import '../providers/band_providers.dart';
import '../view_models/band_edit_view_model.dart';
import '../widgets/band_edit_sections.dart';
import '../widgets/band_option_section.dart';
import '../../../../shared/widgets/photo_source_sheet.dart';
import '../widgets/region_picker_sheet.dart';

/// 밴드 프로필 수정 (기능명세서 50, Figma `밴드프로필-수정` 1372:21851). docs/api/band-profile.md
///
/// 속한 팀원이면 누구나 연다. 권한은 서버가 최종 판단하고, 팀원이 아니면 안내 후 닫는다.
/// 칩·지역은 밴드 만들기(JECT-184)와 같은 서버 코드 목록과 위젯을 쓴다.
class BandEditView extends ConsumerWidget {
  const BandEditView({
    super.key,
    required this.bandId,
    required this.onClose,
    required this.onSaved,
  });

  final int bandId;

  /// 저장하지 않고 닫는다 (뒤로, 고칠 수 없음 안내 뒤).
  final VoidCallback onClose;

  /// 저장했다. 프로필은 ViewModel이 다시 읽게 해 두었다.
  final VoidCallback onSaved;

  static const nameFieldKey = ValueKey('band_edit_name');
  static const nameMessageKey = ValueKey('band_edit_name_message');
  static const genreCustomFieldKey = ValueKey('band_edit_genre_custom');
  static const positionCustomFieldKey = ValueKey('band_edit_position_custom');
  static const regionDropdownKey = ValueKey('band_edit_region');
  static const districtChipsKey = ValueKey('band_edit_districts');
  static const districtRetryKey = ValueKey('band_edit_districts_retry');
  static const introductionFieldKey = ValueKey('band_edit_introduction');
  static const optionsRetryKey = ValueKey('band_edit_options_retry');
  static const undoLinkKey = ValueKey('band_edit_undo_link');
  static const saveButtonKey = ValueKey('band_edit_save');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = bandEditViewModelProvider(bandId);
    final status = ref.watch(provider.select((state) => state.status));
    final saving = ref.watch(provider.select((state) => state.saving));

    ref.listen(provider, (previous, next) {
      if (next.saved && previous?.saved != true) onSaved();
      if (next.status == BandEditStatus.notEditable &&
          previous?.status == BandEditStatus.ready) {
        _showNotEditable(context);
      }
      if (next.failure case final failure? when previous?.failure == null) {
        _showSaveFailure(context, failure);
      }
    });

    return PopScope(
      // 시스템 뒤로 가기도 상단 버튼과 같다. 저장 중에는 닫지 않는다.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !saving) onClose();
      },
      // 안내(링크 삭제·사진)는 아래 고정된 "수정 완료" 위에 띄운다 (Figma 3104:47574).
      child: AppToastInset(
        bottom: AppButtonTokens.largeHeight + AppSpacing.x2 * 2,
        child: Scaffold(
          appBar: hasCompactKeyboardLayout(context)
              ? null
              : AppTopBar(
                  title: '밴드 프로필 수정',
                  leading: AppIconButton(
                    icon: const AppIcon(AppIcons.arrowBack),
                    tooltip: '뒤로',
                    onPressed: saving ? null : onClose,
                  ),
                ),
          body: SafeArea(
            child: switch (status) {
              BandEditStatus.loading => const LoadingView(),
              BandEditStatus.loadFailed => ErrorView(
                message: '밴드 정보를 불러오지 못했어요. 다시 시도해 주세요.',
                actionLabel: '다시 시도',
                onAction: ref.read(provider.notifier).retryLoad,
              ),
              BandEditStatus.notEditable => const EmptyView(
                message: '이 밴드의 프로필을 수정할 수 없어요.',
              ),
              BandEditStatus.ready => _EditForm(bandId: bandId),
            },
          ),
        ),
      ),
    );
  }

  /// 고치는 사이 팀원이 아니게 됐거나 밴드가 없어졌다. 확인하면 닫는다.
  Future<void> _showNotEditable(BuildContext context) async {
    await showAppDialog(
      context,
      title: '프로필을 수정할 수 없어요',
      message: '밴드 팀원만 수정할 수 있어요.',
      confirmLabel: '확인',
    );
    onClose();
  }

  /// 저장 실패. 입력은 그대로 두어 다시 누를 수 있다. 회원 없음은 세션이 끝나 알리지 않는다.
  void _showSaveFailure(BuildContext context, BandFailureReason failure) {
    final (title, message) = switch (failure) {
      BandFailureReason.invalidInput => ('수정하지 못했어요', '입력한 정보를 다시 확인해 주세요.'),
      BandFailureReason.network => ('수정하지 못했어요', '네트워크 상태를 확인하고 다시 시도해 주세요.'),
      BandFailureReason.photoRejected => (
        '사진을 올리지 못했어요',
        '사진은 10MB까지 올릴 수 있어요. 다시 시도해 주세요.',
      ),
      BandFailureReason.photoUploadFailed => (
        '사진을 올리지 못했어요',
        '잠시 후 다시 시도해 주세요.',
      ),
      // 합류 실패 이유는 수정에서 오지 않는다.
      BandFailureReason.unknown ||
      BandFailureReason.inviteNotFound ||
      BandFailureReason.alreadyMember => ('수정하지 못했어요', '잠시 후 다시 시도해 주세요.'),
      BandFailureReason.userNotFound => (null, null),
    };
    if (title == null) return;
    showAppDialog(context, title: title, message: message, confirmLabel: '확인');
  }
}

/// 읽기가 끝난 뒤의 입력 화면. 처음 만들 때 입력칸을 읽은 값으로 채운다.
class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.bandId});

  final int bandId;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final _provider = bandEditViewModelProvider(widget.bandId);
  late final _initial = ref.read(_provider).form;
  late final _name = TextEditingController(text: _initial?.name);
  late final _genreCustomName = TextEditingController(
    text: _initial?.genreCustomName,
  );
  late final _positionCustomName = TextEditingController(
    text: _initial?.positionCustomName,
  );
  late final _introduction = TextEditingController(
    text: _initial?.introduction,
  );

  @override
  void dispose() {
    _name.dispose();
    _genreCustomName.dispose();
    _positionCustomName.dispose();
    _introduction.dispose();
    super.dispose();
  }

  Future<void> _pickRegion(BandOptions options, String selectedCode) async {
    final code = await showRegionPickerSheet(
      context,
      regions: options.regions,
      selectedCode: selectedCode,
    );
    if (code == null || !mounted) return;
    await ref.read(_provider.notifier).selectRegion(code);
  }

  /// 마지막으로 연 사진 고르기 (대표 사진·사진 칸). "다시 고르기"가 같은 곳을 다시 연다.
  Future<void> Function(PhotoSource source)? _lastPick;

  /// 앨범·카메라를 묻고 고른 곳에서 사진을 가져온다.
  Future<void> _choose(Future<void> Function(PhotoSource source) pick) async {
    _lastPick = pick;
    final source = await pickPhotoSource(context);
    if (source != null && mounted) await pick(source);
  }

  /// 줄의 ✕. 적어 둔 링크를 지웠으면 "링크를 삭제했어요." 안내에서 되돌릴 수 있다 (Figma 3104:47574).
  void _removeLink(
    List<String> urls,
    int index, {
    required ValueChanged<int> remove,
    required void Function(int index, String url) restore,
  }) {
    final url = index < urls.length ? urls[index] : '';
    remove(index);
    if (url.trim().isEmpty) return;
    final colors = context.colors;
    showAppToast(
      context,
      '링크를 삭제했어요.',
      actionLabel: '되돌리기',
      actionKey: BandEditView.undoLinkKey,
      onAction: () => restore(index, url),
      backgroundColor: colors.primaryTintSurface,
      foregroundColor: colors.statusPositive,
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.read(_provider.notifier);
    ref.listen(_provider.select((state) => state.photoProblem), (_, problem) {
      if (problem == null) return;
      showPhotoProblem(
        context,
        problem,
        retry: () => _choose(_lastPick ?? viewModel.addPhoto),
      );
    });
    final state = ref.watch(_provider);
    final form = state.form;
    if (form == null) return const SizedBox.shrink();
    final options = ref.watch(bandOptionsProvider);
    final locked = state.locked;
    final colors = context.colors;
    final textStyles = context.textStyles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x2_5,
              AppSpacing.x5,
              AppSpacing.x8,
            ),
            children: [
              Center(
                child: BandEditProfilePhoto(
                  imageUrl: form.profileImageUrl,
                  picked: state.profilePhoto,
                  onTap: state.canPickPhoto
                      ? () => _choose(viewModel.pickProfilePhoto)
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.x8),
              AppFormSection(
                title: '밴드 이름',
                children: [
                  AppTextField(
                    key: BandEditView.nameFieldKey,
                    controller: _name,
                    hintText: '이름을 입력해 주세요.',
                    enabled: !locked,
                    invalid: state.nameProblem != null,
                    textInputAction: TextInputAction.done,
                    onChanged: viewModel.changeName,
                    suffix: Text(
                      '${form.name.trim().length}/$bandNameMaxLength',
                      style: textStyles.caption1Regular.copyWith(
                        color: colors.labelAlternative,
                      ),
                    ),
                  ),
                  // 밴드 만들기(BandBasicsView)와 같은 문구다.
                  if (state.nameProblem case final problem?)
                    Text(
                      switch (problem) {
                        BandNameProblem.invalidLength =>
                          '밴드 이름은 1~$bandNameMaxLength자로 입력해 주세요',
                        BandNameProblem.invalidCharacter =>
                          '한글, 영문, 숫자, 공백만 쓸 수 있어요',
                      },
                      key: BandEditView.nameMessageKey,
                      style: textStyles.caption1Regular.copyWith(
                        color: colors.statusDestructive,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.x8),
              ...switch (options) {
                AsyncData(value: final options) => _optionSections(
                  state,
                  options,
                  viewModel,
                ),
                AsyncError() => [
                  BandOptionsError(
                    retryKey: BandEditView.optionsRetryKey,
                    onRetry: () => ref.invalidate(bandOptionsProvider),
                  ),
                ],
                _ => [const LoadingView()],
              },
              const SizedBox(height: AppSpacing.x8),
              AppFormSection(
                title: '밴드 소개',
                children: [
                  AppTextArea(
                    key: BandEditView.introductionFieldKey,
                    controller: _introduction,
                    hintText: '우리 밴드를 소개해 주세요.',
                    enabled: !locked,
                    maxLength: introductionMaxLength,
                    onChanged: viewModel.changeIntroduction,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.x8),
              BandSnsUrlsSection(
                urls: form.snsUrls,
                onAdd: !locked && state.canAddSnsUrl
                    ? viewModel.addSnsUrl
                    : null,
                onChanged: locked ? null : viewModel.changeSnsUrl,
                onRemove: locked
                    ? null
                    : (i) => _removeLink(
                        form.snsUrls,
                        i,
                        remove: viewModel.removeSnsUrl,
                        restore: viewModel.restoreSnsUrl,
                      ),
              ),
              const SizedBox(height: AppSpacing.x8),
              BandVideoUrlsSection(
                urls: form.videoUrls,
                onAdd: state.canAddVideoUrl ? viewModel.addVideoUrl : null,
                onChanged: locked ? null : viewModel.changeVideoUrl,
                onRemove: locked
                    ? null
                    : (i) => _removeLink(
                        form.videoUrls,
                        i,
                        remove: viewModel.removeVideoUrl,
                        restore: viewModel.restoreVideoUrl,
                      ),
              ),
              const SizedBox(height: AppSpacing.x8),
              BandPhotosEditor(
                photos: state.photos,
                onAdd: state.canAddPhoto
                    ? () => _choose(viewModel.addPhoto)
                    : null,
                onRemove: locked ? null : viewModel.removePhoto,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x2,
            AppSpacing.x5,
            AppSpacing.x2,
          ),
          child: AppButton(
            key: BandEditView.saveButtonKey,
            label: '수정 완료',
            loading: state.saving,
            onPressed: state.canSave ? viewModel.save : null,
          ),
        ),
      ],
    );
  }

  List<Widget> _optionSections(
    BandEditState state,
    BandOptions options,
    BandEditViewModel viewModel,
  ) {
    final form = state.form!;
    final locked = state.locked;
    return [
      BandOptionSection(
        title: '연주 장르',
        hint: '여러 개 선택할 수 있어요.',
        options: options.genres,
        selectedCodes: form.genreCodes,
        onToggle: locked ? null : viewModel.toggleGenre,
        customSelected: state.genreCustomSelected,
        customValue: form.genreCustomName ?? '',
        customFieldKey: BandEditView.genreCustomFieldKey,
        customController: _genreCustomName,
        customHint: '장르를 입력해 주세요.',
        onCustomChanged: viewModel.changeGenreCustomName,
      ),
      const SizedBox(height: AppSpacing.x8),
      AppFormSection(
        title: '연주 기간',
        children: [
          AppChipGroup(
            labels: [for (final option in options.careerLevels) option.label],
            selectedIndexes: {
              for (final (i, option) in options.careerLevels.indexed)
                if (option.code == form.careerLevel) i,
            },
            onTap: locked
                ? null
                : (i) =>
                      viewModel.selectCareerLevel(options.careerLevels[i].code),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.x8),
      BandOptionSection(
        title: '연주 포지션',
        hint: '우리 팀 포지션을 모두 선택해 주세요.',
        options: options.positions,
        selectedCodes: form.positionCodes,
        onToggle: locked ? null : viewModel.togglePosition,
        customSelected: state.positionCustomSelected,
        customValue: form.positionCustomName ?? '',
        customFieldKey: BandEditView.positionCustomFieldKey,
        customController: _positionCustomName,
        customHint: '포지션을 입력해 주세요.',
        onCustomChanged: viewModel.changePositionCustomName,
      ),
      const SizedBox(height: AppSpacing.x8),
      AppFormSection(
        title: '활동 지역',
        children: [
          AppDropdown(
            key: BandEditView.regionDropdownKey,
            hintText: '지역을 선택해 주세요.',
            value: _labelOf(options.regions, form.regionCode),
            onTap: locked ? null : () => _pickRegion(options, form.regionCode),
          ),
          _districts(state, viewModel),
        ],
      ),
    ];
  }

  /// Figma: 드롭다운 바로 아래 시·군·구 칩. 밴드 만들기와 같은 규칙이다.
  Widget _districts(BandEditState state, BandEditViewModel viewModel) =>
      switch (state.districtOptions) {
        AsyncData(value: final options) when options.isNotEmpty => AppChipGroup(
          key: BandEditView.districtChipsKey,
          labels: [for (final option in options) option.label],
          selectedIndexes: {
            for (final (i, option) in options.indexed)
              if (state.form!.districtCodes.contains(option.code)) i,
          },
          onTap: state.locked
              ? null
              : (i) => viewModel.toggleDistrict(options[i].code),
        ),
        AsyncLoading() => const LoadingView(),
        _ => BandOptionsError(
          retryKey: BandEditView.districtRetryKey,
          message: state.districtOptions.hasError
              ? '시·군·구 목록을 불러오지 못했어요.'
              : '선택할 수 있는 시·군·구가 없어요.',
          onRetry: viewModel.retryDistricts,
        ),
      };

  static String? _labelOf(List<BandOption> options, String code) {
    for (final option in options) {
      if (option.code == code) return option.label;
    }
    return null;
  }
}
