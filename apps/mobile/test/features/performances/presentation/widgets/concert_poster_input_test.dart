import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/performances/presentation/providers/concert_poster_picker_provider.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_poster_input.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/image_input.dart';

class _Picker implements PhotoPicker {
  _Picker(this.responses);

  final List<Future<PickedPhoto?> Function()> responses;
  final calls = <PhotoSource>[];

  @override
  Future<PickedPhoto?> pick(PhotoSource source) {
    calls.add(source);
    return responses.removeAt(0)();
  }
}

Future<void> _pump(
  WidgetTester tester,
  _Picker picker, {
  bool enabled = true,
  ValueChanged<PickedPhoto>? onSelected,
}) {
  PickedPhoto? photo;
  return tester.pumpWidget(
    ProviderScope(
      overrides: [concertPosterPickerProvider.overrideWithValue(picker)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ConcertPosterInput(
              photo: photo,
              enabled: enabled,
              onSelected: (selection) {
                setState(() => photo = selection);
                onSelected?.call(selection);
              },
            ),
          ),
        ),
      ),
    ),
  );
}

ImageInput _field(WidgetTester tester) =>
    tester.widget<ImageInput>(find.byType(ImageInput));

// 실제 파일 디코딩이 끝나야 이전 포스터를 교체한다.
Future<void> _pickFile(WidgetTester tester) async {
  final pick = _field(tester).onTap! as Future<void> Function();
  await tester.runAsync(pick);
  await tester.pump();
}

void main() {
  late Directory directory;
  late PickedPhoto first;
  late PickedPhoto second;
  late PickedPhoto corrupt;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('concert-poster-test-');
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGMQVDL+DwACFAFmBODefwAAAABJRU5ErkJggg==',
    );
    Future<PickedPhoto> file(String filename, List<int> bytes) async {
      final image = await File('${directory.path}/$filename')
          .writeAsBytes(bytes);
      return PickedPhoto(
        path: image.path,
        sizeBytes: bytes.length,
        contentType: 'image/png',
      );
    }

    first = await file('first.png', png);
    second = await file('second.png', png);
    corrupt = await file('corrupt.png', [0]);
  });
  tearDownAll(() => directory.delete(recursive: true));

  testWidgets('앨범 사진을 미리 보고 취소·읽기 실패는 유지, 새 선택은 교체한다', (tester) async {
    final picker = _Picker([
      () async => first,
      () async => null,
      () async => corrupt,
      () async => second,
    ]);
    final selections = <PickedPhoto>[];
    await _pump(tester, picker, onSelected: selections.add);
    expect(_field(tester).image, isNull);

    await _pickFile(tester);
    expect((_field(tester).image! as FileImage).file.path, first.path);
    await _pickFile(tester);
    expect((_field(tester).image! as FileImage).file.path, first.path);
    await _pickFile(tester);
    expect((_field(tester).image! as FileImage).file.path, first.path);
    expect(find.byType(SnackBar), findsOneWidget);
    await _pickFile(tester);
    expect((_field(tester).image! as FileImage).file.path, second.path);
    expect(selections, [first, second]);
    expect(picker.calls, List.filled(4, PhotoSource.album));
  });

  testWidgets('10MB까지 선택하고 빈 파일·초과 용량·지원하지 않는 형식은 이전 선택을 유지한다', (tester) async {
    const maxBytes = 10 * 1024 * 1024;
    final limit = PickedPhoto(
      path: first.path,
      sizeBytes: maxBytes,
      contentType: 'image/png',
    );
    final invalid = [
      for (final bytes in [0, maxBytes + 1])
        PickedPhoto(
          path: second.path,
          sizeBytes: bytes,
          contentType: 'image/png',
        ),
      for (final type in [null, 'application/pdf'])
        PickedPhoto(
          path: second.path,
          sizeBytes: second.sizeBytes,
          contentType: type,
        ),
    ];
    final picker = _Picker([
      () async => limit,
      for (final photo in invalid) () async => photo,
    ]);
    final selections = <PickedPhoto>[];
    await _pump(tester, picker, onSelected: selections.add);
    await _pickFile(tester);
    for (final _ in invalid) {
      await _pickFile(tester);
      expect((_field(tester).image! as FileImage).file.path, first.path);
    }
    expect(selections, [limit]);
  });

  testWidgets('앨범이 열려 있을 때 다시 누르거나 화면을 닫으면 결과를 무시한다', (tester) async {
    final pending = Completer<PickedPhoto?>();
    final picker = _Picker([() => pending.future]);
    await _pump(tester, picker);
    final tap = _field(tester).onTap!;
    tap();
    tap();
    await tester.pump();
    expect(_field(tester).onTap, isNull);
    expect(picker.calls, [PhotoSource.album]);

    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete(first);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('권한을 거절하면 안내하고 잠근 폼에서는 앨범을 열지 않는다', (tester) async {
    final picker = _Picker([
      () async => throw const PhotoAccessDenied(PhotoSource.album),
    ]);
    await _pump(tester, picker, enabled: false);
    expect(_field(tester).onTap, isNull);
    await _pump(tester, picker);
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(_field(tester).onTap, isNotNull);
    expect(_field(tester).image, isNull);
  });
}
