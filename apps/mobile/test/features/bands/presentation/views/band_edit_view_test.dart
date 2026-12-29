import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_edit_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_edit_sections.dart';
import 'package:highfive/shared/widgets/photo_source_sheet.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/data/services/upload_service.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../helpers/keyboard_layout.dart';

const _options = (
  genres: [(code: 'ROCK', label: '록'), (code: 'INDIE', label: '인디')],
  positions: [(code: 'VOCAL', label: '보컬'), (code: 'DRUM', label: '드럼')],
  careerLevels: [(code: 'Y1_TO_3', label: '1~3년')],
  regions: [(code: 'SEOUL', label: '서울')],
);

const _form = BandProfileForm(
  name: '새벽세시',
  genreCodes: ['ROCK'],
  positionCodes: ['VOCAL'],
  careerLevel: 'Y1_TO_3',
  regionCode: 'SEOUL',
  districtCodes: ['11440'],
  introduction: '홍대 밴드',
);

class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  @override
  Future<BandOptions> fetchOptions() async => _options;

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) async => [
    (code: 'ALL', label: '서울 전체'),
    (code: '11440', label: '마포구'),
  ];
}

class _FakePhotoPicker extends PhotoPicker {
  _FakePhotoPicker() : super(ImagePicker());

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async => const PickedPhoto(
    path: '/tmp/new.jpg',
    sizeBytes: 1024,
    contentType: 'image/jpeg',
  );
}

class _FakeUploadRepository extends UploadRepository {
  _FakeUploadRepository() : super(UploadService(Dio(), Dio()));

  final purposes = <UploadPurpose>[];

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    purposes.add(purpose);
    return 'https://cdn.test/new.jpg';
  }
}

class _DeferredProfileRepository extends FakeBandProfileRepository {
  _DeferredProfileRepository(BandProfileForm form)
    : super(
        profiles: const {
          3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true),
        },
        forms: {3: form},
      );

  var response = Completer<void>();
  var saves = 0;

  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) async {
    saves++;
    await response.future;
    return super.updateProfile(bandId, form);
  }
}

/// 화면을 띄우고 닫기·저장 콜백 기록을 돌려받는다.
Future<List<String>> _pump(
  WidgetTester tester, {
  FakeBandProfileRepository? profiles,
  _FakeUploadRepository? upload,
}) async {
  final calls = <String>[];
  // 입력칸이 모두 보이도록 화면을 길게 둔다.
  tester.view.physicalSize = const Size(375, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandProfileRepositoryProvider.overrideWithValue(
          profiles ??
              FakeBandProfileRepository(
                profiles: const {
                  3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true),
                },
                forms: const {3: _form},
              ),
        ),
        bandRepositoryProvider.overrideWithValue(_FakeBandRepository()),
        bandSessionExpiryProvider.overrideWithValue(SessionExpiry()),
        bandPhotoPickerProvider.overrideWithValue(_FakePhotoPicker()),
        bandUploadRepositoryProvider.overrideWithValue(
          upload ?? _FakeUploadRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandEditView(
          bandId: 3,
          onClose: () => calls.add('close'),
          onSaved: () => calls.add('saved'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

AppButton _save(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandEditView.saveButtonKey));

void main() {
  for (final video in [false, true]) {
    final prefix = video ? 'band_edit_video' : 'band_edit_sns';
    final max = video ? 5 : 3;
    testWidgets('빈 ${video ? '영상' : 'SNS'}의 링크 추가 첫 탭에 두 번째 행이 보인다', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.byKey(ValueKey('${prefix}_0')), findsOneWidget);
      expect(find.byKey(ValueKey('${prefix}_1')), findsNothing);
      final add = find.byKey(ValueKey('${prefix}_add'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
      expect(find.byKey(ValueKey('${prefix}_1')), findsOneWidget);
      for (var count = 2; count < max; count++) {
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pump();
      }
      expect(tester.widget<TextButton>(add).onPressed, isNull);
      expect(find.byKey(ValueKey('${prefix}_$max')), findsNothing);
      for (var i = 0; i < max; i++) {
        final field = find.byKey(ValueKey('${prefix}_$i'));
        expect(
          tester
              .widget<TextField>(
                find.descendant(of: field, matching: find.byType(TextField)),
              )
              .controller!
              .text,
          isEmpty,
        );
      }
      expect(_save(tester).onPressed, isNull);
    });
  }

  for (final video in [false, true]) {
    final prefix = video ? 'band_edit_video' : 'band_edit_sns';
    final max = video ? 5 : 3;
    testWidgets('기존 ${video ? '영상' : 'SNS'} 초과 목록을 보존하고 안내에 따라 고쳐 저장한다', (
      tester,
    ) async {
      final urls = [for (var i = 0; i <= max; i++) 'https://example.com/$i'];
      final legacy = video
          ? _form.copyWith(videoUrls: urls)
          : _form.copyWith(snsUrls: urls);
      final profiles = _DeferredProfileRepository(legacy);
      final calls = await _pump(tester, profiles: profiles);
      await tester.enterText(
        find.byKey(BandEditView.introductionFieldKey),
        '소개만 수정',
      );
      await tester.pump();
      final last = find.byKey(ValueKey('${prefix}_$max'));
      await tester.ensureVisible(last);
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: last, matching: find.byType(TextField)),
            )
            .controller!
            .text,
        urls.last,
      );
      final error = find.byKey(ValueKey('${prefix}_limit_error'));
      expect(error, findsOneWidget);
      await tester.ensureVisible(error);
      final feedback = tester.widget<Text>(error);
      expect(feedback.data, contains('${max + 1}'));
      expect(feedback.data, contains('$max'));
      expect(_save(tester).onPressed, isNull);
      expect(profiles.saves, 0);
      final remove = find.byKey(ValueKey('${prefix}_remove_$max'));
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pump();
      expect(error, findsNothing);
      expect(_save(tester).onPressed, isNotNull);
      await tester.tap(find.byKey(BandEditView.saveButtonKey));
      await tester.pump();
      expect(_save(tester).onPressed, isNull);
      final first = find.byKey(ValueKey('${prefix}_0'));
      await tester.ensureVisible(first);
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: first, matching: find.byType(TextField)),
            )
            .enabled,
        isFalse,
      );
      profiles.response.completeError(
        const BandFailure(BandFailureReason.network),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(_save(tester).onPressed, isNotNull);
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: first, matching: find.byType(TextField)),
            )
            .controller!
            .text,
        urls.first,
      );
      profiles.response = Completer<void>()..complete();
      await tester.tap(find.byKey(BandEditView.saveButtonKey));
      await tester.pumpAndSettle();
      expect(calls, ['saved']);
      final saved = (await profiles.fetchForm(3))!;
      expect(video ? saved.videoUrls : saved.snsUrls, urls.take(max).toList());
    });
  }

  for (final (index, (invalid, reason)) in [
    ('https://example.com/${'😀' * 241}', '500'),
    ('https://example.com/a b', '공백'),
    ('https://example.com/a\u200bb', '문자'),
    ('https://example.com/a\u0000b', '문자'),
    ('ftp://example.com/live', 'https://'),
    ('https:///live', '도메인'),
  ].indexed) {
    testWidgets('기존 영상 오류 $index 원인 $reason 안내 후 직접 수정할 수 있다', (tester) async {
      final profiles = FakeBandProfileRepository(
        profiles: const {
          3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true),
        },
        forms: {
          3: _form.copyWith(videoUrls: [invalid]),
        },
      );
      await _pump(tester, profiles: profiles);
      await tester.enterText(
        find.byKey(BandEditView.introductionFieldKey),
        '소개만 수정',
      );
      await tester.pump();
      final field = find.byKey(BandVideoUrlsSection.fieldKey(0));
      await tester.ensureVisible(field);
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: field, matching: find.byType(TextField)),
            )
            .controller!
            .text,
        invalid,
      );
      final error = find.byKey(const ValueKey('band_edit_video_error_0'));
      expect(error, findsOneWidget);
      await tester.ensureVisible(error);
      expect(tester.widget<Text>(error).data, contains(reason));
      expect(_save(tester).onPressed, isNull);
      await tester.enterText(field, 'https://youtube.com/watch?v=fixed&t=42');
      await tester.pump();
      expect(error, findsNothing);
      await tester.tap(find.byKey(BandEditView.saveButtonKey));
      await tester.pumpAndSettle();
      expect((await profiles.fetchForm(3))!.videoUrls, [
        'https://youtube.com/watch?v=fixed&t=42',
      ]);
    });
  }

  testWidgets('빈 SNS·영상에서 바로 입력하고 잘못된 영상은 저장을 막는다', (tester) async {
    final calls = await _pump(tester);
    final sns = find.byKey(BandSnsUrlsSection.fieldKey(0));
    final video = find.byKey(BandVideoUrlsSection.fieldKey(0));
    expect(sns, findsOneWidget);
    expect(video, findsOneWidget);
    expect(tester.getSize(sns).height, 47);
    expect(tester.getSize(video).height, 47);
    await tester.ensureVisible(video);
    await tester.enterText(video, 'https://example.com/a\u2003b');
    await tester.pump();
    expect(_save(tester).onPressed, isNull);
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: video, matching: find.byType(TextField)),
          )
          .decoration!
          .enabledBorder!
          .borderSide
          .color,
      AppTheme.light.extension<AppColors>()!.statusDestructive,
    );
    await tester.enterText(video, ' https://youtube.com/watch?v=live&t=42 ');
    await tester.pump();
    expect(_save(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();
    expect(calls, ['saved']);
  });

  testWidgets('영상과 SNS 추가 한도를 각각 지키고 행 사이 간격은 8이다', (tester) async {
    await _pump(tester);
    for (var i = 0; i < 3; i++) {
      final add = find.byKey(BandSnsUrlsSection.addButtonKey);
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
    }
    expect(
      tester
          .widget<TextButton>(find.byKey(BandSnsUrlsSection.addButtonKey))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(BandVideoUrlsSection.addButtonKey))
          .onPressed,
      isNotNull,
    );
    final a = tester.getRect(find.byKey(BandSnsUrlsSection.fieldKey(0)));
    final b = tester.getRect(find.byKey(BandSnsUrlsSection.fieldKey(1)));
    expect(b.top - a.bottom, 8);
    for (var i = 0; i < 5; i++) {
      final add = find.byKey(BandVideoUrlsSection.addButtonKey);
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
    }
    expect(
      tester
          .widget<TextButton>(find.byKey(BandVideoUrlsSection.addButtonKey))
          .onPressed,
      isNull,
    );
    final remove = find.byKey(BandSnsUrlsSection.removeKey(1));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<TextButton>(find.byKey(BandSnsUrlsSection.addButtonKey))
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(BandVideoUrlsSection.addButtonKey))
          .onPressed,
      isNull,
    );
  });

  testWidgets('적어 둔 링크를 지우면 안내가 뜨고 되돌리기로 같은 자리에 돌아온다', (tester) async {
    final profiles = FakeBandProfileRepository(
      profiles: const {3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true)},
      forms: {
        3: _form.copyWith(
          snsUrls: ['https://example.com/first', 'https://example.com/middle'],
        ),
      },
    );
    await _pump(tester, profiles: profiles);
    String fieldText(int i) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(BandSnsUrlsSection.fieldKey(i)),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    final remove = find.byKey(BandSnsUrlsSection.removeKey(0));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(fieldText(0), 'https://example.com/middle');

    await tester.tap(find.byKey(BandEditView.undoLinkKey));
    await tester.pumpAndSettle();
    expect(fieldText(0), 'https://example.com/first');
    expect(fieldText(1), 'https://example.com/middle');
    expect(find.byKey(BandEditView.undoLinkKey), findsNothing);
  });

  testWidgets('SNS 링크를 최대 개수까지 채우면 연두 한도 안내를 보인다', (tester) async {
    final profiles = FakeBandProfileRepository(
      profiles: const {3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true)},
      forms: {
        3: _form.copyWith(
          snsUrls: [
            for (var i = 0; i < BandProfileForm.snsUrlMax; i++)
              'https://example.com/$i',
          ],
        ),
      },
    );
    await _pump(tester, profiles: profiles);

    expect(
      find.byKey(const ValueKey('band_edit_sns_limit_notice')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('band_edit_video_limit_notice')),
      findsNothing,
    );
  });

  testWidgets('SNS 가운데 행을 지운 뒤 남은 입력과 영상이 저장된다', (tester) async {
    final profiles = FakeBandProfileRepository(
      profiles: const {3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true)},
      forms: {
        3: _form.copyWith(
          snsUrls: [
            'https://example.com/first',
            'https://example.com/middle',
            'https://example.com/last',
          ],
          videoUrls: ['https://youtube.com/watch?v=keep&t=42'],
        ),
      },
    );
    await _pump(tester, profiles: profiles);
    final remove = find.byKey(BandSnsUrlsSection.removeKey(1));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final last = find.byKey(BandSnsUrlsSection.fieldKey(1));
    await tester.enterText(last, 'https://example.com/edited-last');
    await tester.pump();
    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();
    final saved = (await profiles.fetchForm(3))!;
    expect(saved.snsUrls, [
      'https://example.com/first',
      'https://example.com/edited-last',
    ]);
    expect(saved.videoUrls, ['https://youtube.com/watch?v=keep&t=42']);
  });

  testWidgets('기존 영상을 고치고 가운데 행을 지워도 SNS와 형제 영상 순서를 보존한다', (tester) async {
    final profiles = FakeBandProfileRepository(
      profiles: const {3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true)},
      forms: {
        3: _form.copyWith(
          snsUrls: ['https://example.com/contact'],
          videoUrls: [
            'https://youtube.com/watch?v=first&t=42',
            'https://youtu.be/middle',
            'https://youtu.be/last',
          ],
        ),
      },
    );
    final calls = await _pump(tester, profiles: profiles);
    final first = find.byKey(const ValueKey('band_edit_video_0'));
    expect(first, findsOneWidget);
    await tester.ensureVisible(first);
    await tester.enterText(first, 'https://youtube.com/watch?v=edited&t=99');
    await tester.pump();
    final remove = find.byKey(const ValueKey('band_edit_video_remove_1'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final last = find.descendant(
      of: find.byKey(const ValueKey('band_edit_video_1')),
      matching: find.byType(TextField),
    );
    expect(
      tester.widget<TextField>(last).controller!.text,
      'https://youtu.be/last',
    );
    await tester.enterText(last, 'https://youtu.be/last-edited');
    await tester.pump();
    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();
    expect(calls, ['saved']);
    final saved = (await profiles.fetchForm(3))!;
    expect(saved.snsUrls, ['https://example.com/contact']);
    expect(saved.videoUrls, [
      'https://youtube.com/watch?v=edited&t=99',
      'https://youtu.be/last-edited',
    ]);
  });

  testWidgets('좁은 화면에서 키보드를 열어도 입력 중인 글자와 하단 버튼이 보인다', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(BandSnsUrlsSection.addButtonKey));
    await checkKeyboardLayout(
      tester,
      fieldKey: BandSnsUrlsSection.fieldKey(0),
      actionKey: BandEditView.saveButtonKey,
      input: 'https://example.com/site',
    );
  });

  testWidgets('읽은 값으로 채우고 바뀐 것이 없으면 수정 완료가 꺼져 있다', (tester) async {
    await _pump(tester);

    expect(find.text('새벽세시'), findsOneWidget);
    expect(find.text('홍대 밴드'), findsOneWidget);
    expect(find.text('마포구'), findsOneWidget);
    // 최대 개수 전에는 연두 한도 안내가 없다.
    expect(
      find.byKey(const ValueKey('band_edit_sns_limit_notice')),
      findsNothing,
    );
    expect(find.byKey(BandPhotosEditor.limitNoticeKey), findsNothing);
    expect(find.text('0/10'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('소개를 고치고 수정 완료를 누르면 저장하고 닫는다', (tester) async {
    final calls = await _pump(tester);

    await tester.enterText(
      find.byKey(BandEditView.introductionFieldKey),
      '홍대 4인조 밴드',
    );
    await tester.pump();
    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();

    expect(calls, ['saved']);
  });

  testWidgets('사진 칸에서 앨범을 고르면 사진이 더해지고 BAND_PHOTO로 올린다', (tester) async {
    final upload = _FakeUploadRepository();
    await _pump(tester, upload: upload);

    await tester.tap(find.byKey(BandPhotosEditor.addTileKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(photoAlbumKey));
    await tester.pumpAndSettle();

    expect(find.text('1/10'), findsOneWidget);
    expect(find.byKey(BandPhotosEditor.removeKey(0)), findsOneWidget);

    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();
    expect(upload.purposes, [UploadPurpose.bandPhoto]);
  });

  testWidgets('링크 추가를 누르면 입력 줄이 생기고 http(s)가 아니면 안내한다', (tester) async {
    await _pump(tester);

    await tester.tap(find.byKey(BandSnsUrlsSection.addButtonKey));
    await tester.pump();
    await tester.enterText(
      find.byKey(BandSnsUrlsSection.fieldKey(0)),
      'instagram.com/dawn3',
    );
    await tester.pump();

    expect(find.text('http:// 또는 https://로 시작하는 주소를 넣어 주세요.'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('시스템 뒤로 가기는 상단 뒤로 버튼과 같이 닫는다', (tester) async {
    final calls = await _pump(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(calls, ['close']);
  });

  testWidgets('팀원이 아니면 수정할 수 없다고 보인다', (tester) async {
    await _pump(
      tester,
      profiles: FakeBandProfileRepository(
        profiles: const {
          3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: false),
        },
      ),
    );

    expect(find.text('이 밴드의 프로필을 수정할 수 없어요.'), findsOneWidget);
  });
}
