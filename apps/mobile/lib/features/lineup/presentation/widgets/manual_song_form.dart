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
import '../../models/setlist_limits.dart';

Future<LineupSong?> showManualSongForm(
  BuildContext context, {
  required String initialTitle,
  required String bandName,
  required bool allowManualCovers,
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
        child: _ManualSongForm(
          initialTitle: initialTitle,
          bandName: bandName,
          allowManualCovers: allowManualCovers,
        ),
      ),
    ),
  ),
);

class _ManualSongForm extends StatefulWidget {
  const _ManualSongForm({
    required this.initialTitle,
    required this.bandName,
    required this.allowManualCovers,
  });

  final String initialTitle;
  final String bandName;
  final bool allowManualCovers;

  @override
  State<_ManualSongForm> createState() => _ManualSongFormState();
}

class _ManualSongFormState extends State<_ManualSongForm> {
  late final _title = TextEditingController(text: widget.initialTitle);
  final _artist = TextEditingController();
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  bool _useBandName = false;
  String _previousArtist = '';

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _toggleBandName(bool value) {
    setState(() {
      if (value) _previousArtist = _artist.text;
      _useBandName = value;
      _artist.text = value ? widget.bandName : _previousArtist;
    });
  }

  @override
  Widget build(BuildContext context) {
    final allowManualCovers = widget.allowManualCovers;
    final titleLength = allowManualCovers
        ? _title.text.runes.length
        : _title.text.length;
    final artistLength = allowManualCovers
        ? _artist.text.runes.length
        : _artist.text.length;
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
    final validTitle = allowManualCovers
        ? title.isNotEmpty && titleLength <= maxOriginalTitleLength
        : originalTitleValid(_title.text);
    final validArtist = allowManualCovers
        ? _useBandName || artistLength <= maxOriginalArtistLength
        : originalArtistValid(_artist.text);
    final bandNameLabel = allowManualCovers
        ? '자작곡이에요 (아티스트에 우리 밴드 이름이 들어가요)'
        : '아티스트에 우리 밴드 이름 사용';
    final canAdd = validTitle && validArtist && durationValid;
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
                    AppModalHeader(
                      title: allowManualCovers ? '곡 직접 입력' : '자작곡 직접 입력',
                      centered: true,
                    ),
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
                  allowManualCovers
                      ? '검색되지 않는 자작곡이나 국내 곡을 직접 추가해요.'
                      : '곡 제목과 아티스트에는 이모지와 줄바꿈을 쓸 수 없어요.',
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
                      suffix: Text(
                        '$titleLength/$maxOriginalTitleLength',
                        style: small,
                      ),
                      invalid: _title.text.isNotEmpty && !validTitle,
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
                      readOnly: _useBandName,
                      suffix: _useBandName
                          ? null
                          : Text(
                              '$artistLength/$maxOriginalArtistLength',
                              style: small,
                            ),
                      invalid: !validArtist,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
                Row(
                  children: [
                    AppCheckbox(
                      key: const ValueKey('songManual_original'),
                      checked: _useBandName,
                      semanticLabel: bandNameLabel,
                      onChanged: _toggleBandName,
                    ),
                    Expanded(
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        onTap: () => _toggleBandName(!_useBandName),
                        child: Text(
                          bandNameLabel,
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
                      type: allowManualCovers && !_useBandName
                          ? SongType.manual
                          : SongType.original,
                      songTitle: title,
                      artist:
                          artist.isEmpty || (allowManualCovers && _useBandName)
                          ? null
                          : artist,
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
