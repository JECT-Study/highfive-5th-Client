import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/lineup.dart';

Future<LineupSong?> showManualSongForm(
  BuildContext context, {
  required String initialTitle,
  required String bandName,
}) => showAppBottomSheet<LineupSong>(
  context,
  builder: (context) => Flexible(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        // Figma 2613:44의 612pt 시트에서 공통 손잡이와 바깥 여백을 뺀 본문.
        height:
            612 -
            AppBottomSheetTokens.paddingTop -
            AppBottomSheetTokens.handleHeight -
            AppBottomSheetTokens.gap -
            AppBottomSheetTokens.paddingBottom,
        child: _ManualSongForm(initialTitle: initialTitle, bandName: bandName),
      ),
    ),
  ),
);

class _ManualSongForm extends StatefulWidget {
  const _ManualSongForm({required this.initialTitle, required this.bandName});

  final String initialTitle;
  final String bandName;

  @override
  State<_ManualSongForm> createState() => _ManualSongFormState();
}

class _ManualSongFormState extends State<_ManualSongForm> {
  late final _title = TextEditingController(text: widget.initialTitle);
  final _artist = TextEditingController();
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  bool _original = false;
  String _previousArtist = '';

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _toggleOriginal(bool value) {
    setState(() {
      if (value) _previousArtist = _artist.text;
      _original = value;
      _artist.text = value ? widget.bandName : _previousArtist;
    });
  }

  @override
  Widget build(BuildContext context) {
    final titleLength = _title.text.runes.length;
    final artistLength = _artist.text.runes.length;
    final minuteText = _minutes.text.trim();
    final secondText = _seconds.text.trim();
    final hasDuration = minuteText.isNotEmpty || secondText.isNotEmpty;
    final minutes = _nonNegativeInt(minuteText);
    final seconds = _nonNegativeInt(secondText);
    final durationValid =
        !hasDuration ||
        minutes != null &&
            seconds != null &&
            seconds < 60 &&
            (minutes > 0 || seconds > 0) &&
            minutes <= (2147483647 - seconds) ~/ 60;
    final title = _title.text.trim();
    final artist = _artist.text.trim();
    final canAdd =
        title.isNotEmpty &&
        titleLength <= 50 &&
        (_original || artistLength <= 30) &&
        durationValid;
    final small = context.textStyles.caption1Medium.copyWith(
      color: context.colors.labelNeutral,
    );

    Widget numberField(
      String key,
      String unit,
      TextEditingController controller,
    ) => Expanded(
      child: Semantics(
        label: '곡 길이 $unit',
        child: AppTextField(
          key: ValueKey(key),
          controller: controller,
          hintText: '00',
          keyboardType: TextInputType.number,
          invalid: !durationValid,
          onChanged: (_) => setState(() {}),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.x4,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x4,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    const AppModalHeader(title: '곡 직접 입력', centered: true),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppIconButton(
                        key: const ValueKey('songManual_cancel'),
                        icon: const AppIcon(AppIcons.arrowBack),
                        tooltip: '곡 검색으로 돌아가기',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                ),
                Text(
                  '검색되지 않는 자작곡이나 국내 곡을 직접 추가해요.',
                  style: context.textStyles.body1Regular.copyWith(
                    color: context.colors.labelNeutral,
                  ),
                ),
                AppFormSection(
                  title: '곡 제목',
                  required: true,
                  children: [
                    AppTextField(
                      key: const ValueKey('songManual_title'),
                      controller: _title,
                      hintText: '곡 제목을 입력해 주세요',
                      suffix: Text('$titleLength/50', style: small),
                      invalid: titleLength > 50,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
                AppFormSection(
                  title: '아티스트 (선택)',
                  children: [
                    AppTextField(
                      key: const ValueKey('songManual_artist'),
                      controller: _artist,
                      hintText: '아티스트를 입력해 주세요',
                      readOnly: _original,
                      suffix: _original
                          ? null
                          : Text('$artistLength/30', style: small),
                      invalid: !_original && artistLength > 30,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
                Row(
                  children: [
                    AppCheckbox(
                      key: const ValueKey('songManual_original'),
                      checked: _original,
                      semanticLabel: '자작곡이에요',
                      onChanged: _toggleOriginal,
                    ),
                    Expanded(
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        onTap: () => _toggleOriginal(!_original),
                        child: Text(
                          '자작곡이에요 (아티스트에 우리 밴드 이름이 들어가요)',
                          style: context.textStyles.body1Regular,
                        ),
                      ),
                    ),
                  ],
                ),
                AppFormSection(
                  title: '곡 길이 (선택)',
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        // Figma 2613:273의 분·초 입력 그룹 너비.
                        constraints: const BoxConstraints(maxWidth: 228),
                        child: Row(
                          spacing: AppSpacing.x2_5,
                          children: [
                            numberField('songManual_minutes', '분', _minutes),
                            const Text('분'),
                            numberField('songManual_seconds', '초', _seconds),
                            const Text('초'),
                          ],
                        ),
                      ),
                    ),
                    if (!durationValid)
                      Text(
                        '곡 길이는 1초 이상으로 입력해 주세요. 초는 0~59까지 입력할 수 있어요.',
                        style: context.textStyles.caption1Regular.copyWith(
                          color: context.colors.statusDestructive,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        AppButton(
          key: const ValueKey('songManual_submit'),
          label: '추가',
          onPressed: !canAdd
              ? null
              : () {
                  if (ModalRoute.of(context)?.isCurrent != true) return;
                  Navigator.pop(
                    context,
                    LineupSong(
                      type: _original ? SongType.original : SongType.manual,
                      songTitle: title,
                      artist: _original || artist.isEmpty ? null : artist,
                      durationSeconds: hasDuration
                          ? minutes! * 60 + seconds!
                          : null,
                    ),
                  );
                },
        ),
      ],
    );
  }

  static int? _nonNegativeInt(String text) {
    if (text.isEmpty) return 0;
    return RegExp(r'^\d+$').hasMatch(text) ? int.tryParse(text) : null;
  }
}
