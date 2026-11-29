import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_failure.dart';
import '../../models/band_name_check_result.dart';
import '../../models/band_options.dart';
import '../../models/band_rules.dart';
import '../providers/band_providers.dart';
import '../view_models/band_edit_view_model.dart';
import '../widgets/band_edit_sections.dart';
import '../widgets/band_option_section.dart';
import '../widgets/region_picker_sheet.dart';

/// 밴드 프로필 수정 (기능명세서 50, Figma `밴드 프로필 수정` 2216:137061·2216:137215).
///
/// 속한 팀원이면 누구나 연다. 권한은 서버가 최종 판단하고, 팀원이 아니면 안내 후 닫는다.
/// 칩·지역은 밴드 만들기(JECT-184)와 같은 서버 코드 목록과 위젯을 쓴다.
/// 활동 지역은 시·도만 고른다 (Figma의 구 칩은 서버가 받지 않는다, docs/api/band-create.md).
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
  static const checkButtonKey = ValueKey('band_edit_check_name');
  static const nameMessageKey = ValueKey('band_edit_name_message');
  static const genreCustomFieldKey = ValueKey('band_edit_genre_custom');
  static const positionCustomFieldKey = ValueKey('band_edit_position_custom');
  static const regionDropdownKey = ValueKey('band_edit_region');
  static const introductionFieldKey = ValueKey('band_edit_introduction');
  static const optionsRetryKey = ValueKey('band_edit_options_retry');
  static const saveButtonKey = ValueKey('band_edit_save');
  static const undoButtonKey = ValueKey('band_edit_undo');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = bandEditViewModelProvider(bandId);
    final status = ref.watch(provider.select((state) => state.status));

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

    return Scaffold(
      appBar: AppTopBar(
        title: '밴드 프로필 수정',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: onClose,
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
      BandFailureReason.nameTaken => ('이미 사용 중인 밴드 이름이에요', '밴드 이름을 다시 정해 주세요.'),
      BandFailureReason.invalidInput => ('수정하지 못했어요', '입력한 정보를 다시 확인해 주세요.'),
      BandFailureReason.network => ('수정하지 못했어요', '네트워크 상태를 확인하고 다시 시도해 주세요.'),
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

  /// 링크 삭제 안내 (Figma 2216:137215, 공통 `Toast`). 되돌리기 값은 ViewModel이 들고 있다.
  AppToastHandle? _undoToast;

  @override
  void dispose() {
    _undoToast?.dismiss();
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
    ref.read(_provider.notifier).selectRegion(code);
  }

  /// 지울 때마다 다시 띄운다. 되돌리거나 다른 SNS 입력을 하면(값이 null) 닫는다.
  void _onRemovedSnsUrl(({int index, String url})? removed) {
    _undoToast?.dismiss();
    _undoToast = null;
    if (removed == null) return;
    _undoToast = showAppToast(
      context,
      message: '링크를 삭제했어요.',
      trailing: Semantics(
        button: true,
        child: GestureDetector(
          key: BandEditView.undoButtonKey,
          onTap: ref.read(_provider.notifier).undoRemoveSnsUrl,
          child: const Text(
            '되돌리기',
            style: TextStyle(decoration: TextDecoration.underline),
          ),
        ),
      ),
      // 수정 완료 버튼(위아래 여백 8) 위 24. Figma는 버튼 위 약 31이다.
      bottom:
          AppSpacing.x2 +
          AppButtonTokens.largeHeight +
          AppSpacing.x2 +
          AppSpacing.x6,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      _provider.select((state) => state.removedSnsUrl),
      (_, removed) => _onRemovedSnsUrl(removed),
    );
    final state = ref.watch(_provider);
    final form = state.form;
    if (form == null) return const SizedBox.shrink();
    final options = ref.watch(bandOptionsProvider);
    final viewModel = ref.read(_provider.notifier);
    final locked = state.locked;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x4,
              AppSpacing.x5,
              AppSpacing.x8,
            ),
            children: [
              _ProfilePhoto(imageUrl: form.profileImageUrl),
              const SizedBox(height: AppSpacing.x8),
              AppFormSection(
                title: '밴드 이름',
                children: [
                  AppTextField(
                    key: BandEditView.nameFieldKey,
                    controller: _name,
                    hintText: '이름을 입력해 주세요.',
                    enabled: !locked,
                    invalid:
                        state.nameCheck != null &&
                        state.nameCheck != BandNameCheckResult.available,
                    textInputAction: TextInputAction.done,
                    onChanged: viewModel.changeName,
                    suffix: Text(
                      '${form.name.length}/$bandNameMaxLength',
                      style: context.textStyles.caption1Regular.copyWith(
                        color: context.colors.labelAlternative,
                      ),
                    ),
                  ),
                  ?_nameStatus(state),
                  if (state.nameChanged)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppButton(
                        key: BandEditView.checkButtonKey,
                        label: '중복 확인',
                        variant: AppButtonVariant.weak,
                        size: AppButtonSize.small,
                        loading: state.checkingName,
                        onPressed: state.canCheckName && !locked
                            ? viewModel.checkName
                            : null,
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
                _ => [
                  const Center(child: CircularProgressIndicator.adaptive()),
                ],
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
                onRemove: locked ? null : viewModel.removeSnsUrl,
              ),
              const SizedBox(height: AppSpacing.x8),
              BandMediaEditor(
                media: form.media,
                // 밴드 업로드 용도가 서버에 생기면 연결한다 (docs/api/band-profile.md 8).
                onAdd: null,
                onRemove: locked ? null : viewModel.removeMedia,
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
        ],
      ),
    ];
  }

  /// 이름 아래 한 줄. 밴드 만들기(BandBasicsView)와 같은 문구다.
  Widget? _nameStatus(BandEditState state) {
    final colors = context.colors;
    final style = context.textStyles.caption1Regular;
    Text line(String message, Color color) => Text(
      message,
      key: BandEditView.nameMessageKey,
      style: style.copyWith(color: color),
    );

    if (state.nameCheckFailure case final failure?) {
      return line(
        failure == BandFailureReason.network
            ? '밴드 이름을 확인하지 못했어요. 네트워크 상태를 확인해 주세요.'
            : '밴드 이름을 확인하지 못했어요. 잠시 후 다시 시도해 주세요.',
        colors.statusDestructive,
      );
    }
    final result = state.nameCheck;
    if (result == null) return null;
    final available = result == BandNameCheckResult.available;
    return line(switch (result) {
      BandNameCheckResult.available => '사용 가능한 밴드 이름입니다',
      BandNameCheckResult.invalidLength => '밴드 이름은 1~10자로 입력해 주세요',
      BandNameCheckResult.invalidCharacter => forbiddenCharacterMessage,
      BandNameCheckResult.duplicated => '이미 사용 중인 밴드 이름이에요',
      BandNameCheckResult.unavailable => '사용할 수 없는 밴드 이름이에요',
    }, available ? colors.statusPositive : colors.statusDestructive);
  }

  static String? _labelOf(List<BandOption> options, String code) {
    for (final option in options) {
      if (option.code == code) return option.label;
    }
    return null;
  }
}

/// 맨 위 사진과 "사진 변경하기". 밴드 업로드 용도가 서버에 없어 지금은 꺼져 있다.
class _ProfilePhoto extends StatelessWidget {
  const _ProfilePhoto({required this.imageUrl});

  final String? imageUrl;

  static const _size = 100.0; // Figma: 밴드 사진 지름

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final imageUrl = this.imageUrl;
    return Column(
      spacing: AppSpacing.x2,
      children: [
        ClipOval(
          child: SizedBox.square(
            dimension: _size,
            child: ColoredBox(
              color: colors.fillStrong,
              child: imageUrl == null
                  ? null
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.expand(),
                    ),
            ),
          ),
        ),
        Text(
          '사진 변경하기',
          style: context.textStyles.caption1Medium.copyWith(
            color: colors.labelDisable,
          ),
        ),
      ],
    );
  }
}
