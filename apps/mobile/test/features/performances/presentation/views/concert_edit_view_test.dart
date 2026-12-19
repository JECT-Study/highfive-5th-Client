import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/performances/data/repositories/concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/services/concert_edit_service.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_edit_failure.dart';
import 'package:highfive/features/performances/models/concert_edit_form.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/concert_update.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_edit_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_poster_picker_provider.dart';
import 'package:highfive/features/performances/presentation/views/concert_edit_view.dart';
import 'package:highfive/shared/widgets/show/concert_date_sheet.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_dropdown.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';
import 'package:highfive/shared/widgets/app_stepper.dart';
import 'package:highfive/shared/widgets/app_text_field.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/show/image_input.dart';
import 'package:highfive/shared/widgets/show/show_confirm_popup.dart';

import '../../../../helpers/concert_http_adapter.dart';
import '../../../../helpers/concert_poster_album.dart';

const _sample = FakeConcertRepository.sample;

class _Callbacks {
  int closed = 0;
  int saved = 0;
  int deleted = 0;
}

class _PendingDelete extends FakeConcertManagementRepository {
  _PendingDelete(ConcertRepository details)
    : super(details, FakeConcertParticipantsRepository());

  int requests = 0;
  final response = Completer<void>();

  @override
  Future<void> deleteConcert(int concertId) async {
    requests++;
    await response.future;
    await super.deleteConcert(concertId);
  }
}

/// 상세 조회를 실패시키거나 다시 성공시킨다.
class _Details implements ConcertRepository {
  _Details(this.error);

  Object? error;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    if (error case final error?) throw error;
    return _sample;
  }
}

/// 저장 요청을 정해 둔 결과로 끝낸다.
class _Edits implements ConcertEditRepository {
  _Edits(this.respond);

  final Future<void> Function() respond;

  @override
  Future<void> update(int concertId, ConcertUpdate update) => respond();
}

class _HeldRefetch implements ConcertRepository {
  int reads = 0;
  final requested = Completer<void>();
  final response = Completer<ConcertDetail>();

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    if (reads++ < 2) return _sample;
    if (!requested.isCompleted) requested.complete();
    return response.future;
  }
}

Future<_Callbacks> _open(
  WidgetTester tester, {
  FakeConcertEditRepository? repository,
  PhotoPicker? picker,
  Future<ConcertVenue?> Function()? searchVenue,
  UploadRepository? uploads,
  ConcertRepository? details,
  ConcertEditRepository? edits,
  FakeConcertManagementRepository? management,
  double width = 375,
  int concertId = 12,
}) async {
  // 폼 전체가 한 화면에 들어오는 세로 길이. 넘침 검사는 폭으로 한다.
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 1800);
  addTearDown(tester.view.reset);
  final fake = repository ?? FakeConcertEditRepository();
  final commands =
      management ??
      FakeConcertManagementRepository(
        details ?? fake,
        FakeConcertParticipantsRepository(),
      );
  addTearDown(commands.endSession);
  final callbacks = _Callbacks();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (picker != null)
          concertPosterPickerProvider.overrideWithValue(picker),
        if (uploads != null)
          concertPosterUploadRepositoryProvider.overrideWithValue(uploads),
        concertRepositoryProvider.overrideWithValue(details ?? fake),
        concertManagementRepositoryProvider.overrideWithValue(commands),
        concertEditRepositoryProvider.overrideWithValue(edits ?? fake),
        concertEditTodayProvider.overrideWithValue(
          () => DateTime(2026, 11, 28),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        navigatorObservers: [concertEditRouteObserver],
        home: ConcertEditView(
          concertId: concertId,
          onClose: () => callbacks.closed++,
          onSaved: () => callbacks.saved++,
          onSearchVenue: searchVenue,
          onDeleted: () => callbacks.deleted++,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return callbacks;
}

Finder _field(String name) => find.descendant(
  of: find.byKey(ValueKey('concertEdit_$name')),
  matching: find.byType(TextField),
);

TextField _text(WidgetTester tester, String name) =>
    tester.widget<TextField>(_field(name));

AppButton _save(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(const ValueKey('concertEdit_save')));

Finder _undecided(String title) =>
    find.byKey(ValueKey('concertEdit_undecided_$title'));

Finder _popupButtons() => find.descendant(
  of: find.byType(ShowConfirmPopup),
  matching: find.byType(AppButton),
);

Finder _dialogButton() => find.descendant(
  of: find.byType(AppDialog),
  matching: find.byType(AppButton),
);

Finder _stepperButtons() => find.descendant(
  of: find.byKey(const ValueKey('concertEdit_recruitTeamCount')),
  matching: find.byType(IconButton),
);

/// 제목을 바꾸고 수정 완료 → 확인 팝업의 수정하기까지 누른다.
Future<void> _saveTitle(
  WidgetTester tester,
  String title, {
  bool waitForSave = true,
}) async {
  await tester.enterText(_field('title'), title);
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
  await tester.pumpAndSettle();
  await tester.tap(_popupButtons().last);
  if (waitForSave) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  testWidgets('키보드가 올라온 좁은 화면에서 대관비와 저장 버튼이 보인다', (tester) async {
    await _open(tester, width: 404);
    tester.view
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(right: 84)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34);
    await tester.pumpAndSettle();
    final fee = _field('rentalFee');
    await tester.scrollUntilVisible(
      fee,
      180,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('concertEdit_scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.enterText(fee, '50000');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    final save = find.byKey(const ValueKey('concertEdit_save'));
    expect(tester.getRect(save).bottom, lessThanOrEqualTo(568 - 300));
    expect(
      tester.getRect(fee).bottom,
      lessThanOrEqualTo(tester.getRect(save).top),
    );
    expect(fee.hitTestable(), findsOneWidget);
    expect(save.hitTestable(), findsOneWidget);
  });

  testWidgets('공연 입력 영역이 오른쪽 시스템 표시 영역을 침범하지 않는다', (tester) async {
    tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.resetPadding);
    await _open(tester, width: 466);
    expect(
      tester.getRect(find.byKey(const ValueKey('concertEdit_scroll'))).right,
      382,
    );
  });

  testWidgets('장소명과 주소 모두 읽기 전용이고 어느 칸을 눌러도 검색을 연다', (tester) async {
    var searches = 0;
    await _open(
      tester,
      searchVenue: () async {
        searches++;
        return null;
      },
    );
    for (final name in ['place', 'address']) {
      final field = _text(tester, name);
      expect(field.readOnly, isTrue);
      expect(field.onChanged, isNull);
      final before = searches;
      await tester.tap(_field(name));
      await tester.pumpAndSettle();
      expect(searches, before + 1);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(_text(tester, 'place').controller!.text, _sample.place);
      expect(_text(tester, 'address').controller!.text, _sample.address);
      expect(_save(tester).onPressed, isNull);
    }
  });

  testWidgets('미정 해제는 검색으로 이어지고 선택 전에는 장소나 주소가 채워지지 않는다', (tester) async {
    final repository = FakeConcertEditRepository(
      concerts: [_sample.copyWith(place: null, address: null, region: null)],
    );
    const selection = ConcertVenue(name: '새 공연장', address: '서울 마포구 1');
    final results = <ConcertVenue?>[null, selection];
    await _open(
      tester,
      repository: repository,
      searchVenue: () async => results.removeAt(0),
    );
    final checkbox = _undecided('공연 장소');
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(results, hasLength(1));
    expect(tester.widget<AppCheckbox>(checkbox).checked, isTrue);
    expect(_save(tester).onPressed, isNull);
    await tester.tap(_field('address'));
    await tester.pumpAndSettle();
    expect(tester.widget<AppCheckbox>(checkbox).checked, isFalse);
    expect(_text(tester, 'place').controller!.text, selection.name);
    expect(_text(tester, 'address').controller!.text, selection.address);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(_text(tester, 'place').controller!.text, isEmpty);
    expect(_text(tester, 'address').controller!.text, isEmpty);
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('기존 장소를 미정으로 저장하면 장소명·주소·좌표·지역을 함께 비운다', (tester) async {
    final repository = FakeConcertEditRepository(
      concerts: [
        _sample.copyWith(coordinates: (latitude: 37.55, longitude: 126.92)),
      ],
    );
    await _open(
      tester,
      repository: repository,
      searchVenue: () async => fail('미정으로 바꿀 때 검색을 열지 않는다'),
    );
    await tester.tap(_undecided('공연 장소'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    final saved = await repository.fetchDetail(12);
    expect(saved.place, isNull);
    expect(saved.address, isNull);
    expect(saved.coordinates, isNull);
    expect(saved.region, isNull);
  });

  testWidgets('장소 검색을 취소하면 기존 값이 유지되고 선택하면 이름과 전체 주소가 함께 바뀐다', (tester) async {
    ConcertVenue? result;
    final repository = FakeConcertEditRepository();
    await _open(
      tester,
      repository: repository,
      searchVenue: () async => result,
    );
    final search = find.byKey(const ValueKey('concertEdit_venueSearch'));
    final originalName = _text(tester, 'place').controller!.text;
    final originalAddress = _text(tester, 'address').controller!.text;
    await tester.ensureVisible(search);
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(_text(tester, 'place').controller!.text, originalName);
    expect(_text(tester, 'address').controller!.text, originalAddress);
    result = const ConcertVenue(
      name: '선택한 공연장',
      address: '테스트로 7 2층',
      latitude: 35.11,
      longitude: 129.03,
      region: 'BUSAN',
    );
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(_text(tester, 'place').controller!.text, result.name);
    expect(_text(tester, 'address').controller!.text, result.address);
    expect(_save(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    final saved = await repository.fetchDetail(12);
    expect(saved.place, result.name);
    expect(saved.address, result.address);
    expect(saved.coordinates, result.coordinates);
    expect(saved.region, result.region);
  });

  testWidgets('포스터만 교체해도 나가기 확인을 거치며 저장을 확정한 뒤 새 URL을 보낸다', (tester) async {
    const original = 'https://images.example/existing.png';
    final picker = TestPosterAlbum();
    final uploads = TestPosterUploads();
    cachePosterImage(const NetworkImage(original));
    cachePosterImage(picker.preview);
    final adapter = ConcertHttpAdapter((request) => concertResponse({}));
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    final callbacks = await _open(
      tester,
      picker: picker,
      uploads: uploads,
      repository: FakeConcertEditRepository(
        concerts: [_sample.copyWith(posterImageUrl: original)],
      ),
      edits: RemoteConcertEditRepository(ConcertEditService(dio)),
    );
    final poster = find.byType(ImageInput);
    expect(
      tester.widget<ImageInput>(poster).image,
      const NetworkImage(original),
    );
    await tester.tap(
      find.descendant(of: poster, matching: find.byType(InkWell)).first,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<ImageInput>(poster).image, picker.preview);
    expect(_save(tester).onPressed, isNotNull);

    await tester.tap(find.byKey(const ValueKey('concertEdit_close')));
    await tester.pumpAndSettle();
    expect(find.byType(ShowConfirmPopup), findsOneWidget);
    await tester.tap(_popupButtons().first);
    await tester.pumpAndSettle();
    expect(callbacks.closed, 0);

    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    final popup = tester.widget<ShowConfirmPopup>(
      find.byType(ShowConfirmPopup),
    );
    expect(popup.details, hasLength(1));
    expect(uploads.uploaded, isEmpty);
    expect(adapter.requests, isEmpty);
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    final photo = picker.selected;
    expect(uploads.uploaded, [
      (
        UploadPurpose.concertPoster,
        photo.path,
        photo.sizeBytes,
        photo.contentType,
      ),
    ]);
    expect(adapter.requests.single.method, 'PUT');
    expect(
      (adapter.bodies.single as Map)['posterImageUrl'],
      TestPosterUploads.fileUrl,
    );
    expect(callbacks.saved, 1);
  });

  testWidgets('다른 항목만 고치면 포스터를 업로드하지 않고 기존 URL을 보낸다', (tester) async {
    const original = 'https://images.example/existing.png';
    final uploads = TestPosterUploads();
    cachePosterImage(const NetworkImage(original));
    final adapter = ConcertHttpAdapter((request) => concertResponse({}));
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    await _open(
      tester,
      uploads: uploads,
      repository: FakeConcertEditRepository(
        concerts: [_sample.copyWith(posterImageUrl: original)],
      ),
      edits: RemoteConcertEditRepository(ConcertEditService(dio)),
    );
    await _saveTitle(tester, '공연 정보 수정');
    expect(uploads.uploaded, isEmpty);
    expect((adapter.bodies.single as Map)['posterImageUrl'], original);
  });

  testWidgets('주최 대표자는 수정 화면에서 삭제를 취소하거나 확정하고 응답을 기다리는 동안 저장할 수 없다', (
    tester,
  ) async {
    final repository = FakeConcertEditRepository(
      concerts: [
        _sample.copyWith(
          status: ConcertStatus.preparing,
          myPermissions: const ConcertPermissions(
            isHostLeader: true,
            isTeamLeader: true,
          ),
        ),
      ],
    );
    final commands = _PendingDelete(repository);
    final callbacks = await _open(
      tester,
      repository: repository,
      management: commands,
    );
    await tester.enterText(_field('title'), '저장하지 않은 제목');
    await tester.pump();
    final remove = find.byKey(const ValueKey('concert_delete'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().first);
    await tester.pumpAndSettle();
    expect(commands.requests, 0);
    expect(_save(tester).onPressed, isNotNull);

    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pump();
    expect(commands.requests, 1);
    expect(_save(tester).onPressed, isNull);
    expect(tester.widget<AppButton>(remove).onPressed, isNull);
    commands.response.complete();
    await tester.pumpAndSettle();
    expect(callbacks.deleted, 1);
    expect(callbacks.saved, 0);
  });

  testWidgets('종료 공연 수정 화면으로 바로 들어와도 입력·저장 없이 이전 화면으로 돌아간다', (tester) async {
    final callbacks = await _open(
      tester,
      repository: FakeConcertEditRepository(
        concerts: [_sample.copyWith(status: ConcertStatus.ended)],
      ),
    );
    expect(_field('title'), findsNothing);
    expect(find.byKey(const ValueKey('concertEdit_save')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('concertEdit_loadAction')));
    expect(callbacks.closed, 1);
    expect(callbacks.saved, 0);
  });

  testWidgets('연결 전 시간 초과 후 같은 폼에서 재입력 없이 다시 저장한다', (tester) async {
    var attempts = 0;
    final adapter = ConcertHttpAdapter((request) {
      if (++attempts == 1) {
        throw DioException(
          requestOptions: request,
          type: DioExceptionType.connectionTimeout,
        );
      }
      return concertResponse({});
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    final callbacks = await _open(
      tester,
      edits: RemoteConcertEditRepository(ConcertEditService(dio)),
    );
    await _saveTitle(tester, '유지할 편집 제목');
    expect(attempts, 1);
    expect(callbacks.saved, 0);
    await tester.tap(_dialogButton());
    await tester.pumpAndSettle();
    expect(_text(tester, 'title').controller!.text, '유지할 편집 제목');
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(adapter.bodies.first, adapter.bodies.last);
    expect(callbacks.saved, 1);
    expect(callbacks.closed, 0);
  });

  testWidgets('미확인 중 상세가 갱신돼 깨끗한 폼이어도 나가기 확인을 거친다', (tester) async {
    final repository = FakeConcertEditRepository();
    final callbacks = await _open(
      tester,
      repository: repository,
      edits: _Edits(() async {
        throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
      }),
    );
    await _saveTitle(tester, '보낸 제목');
    await tester.tap(_dialogButton());
    await tester.pumpAndSettle();
    await repository.update(
      12,
      ConcertUpdate.fromDetail(_sample).copyWith(title: '보낸 제목'),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ConcertEditView)),
    );
    container.invalidate(concertDetailProvider(12));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('concertEdit_close')));
    await tester.pumpAndSettle();

    expect(callbacks.closed, 0);
    expect(find.byType(ShowConfirmPopup), findsOneWidget);
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    expect(callbacks.closed, 1);
  });

  testWidgets('연도가 다른 날짜 변경은 확인창 양쪽에 연도를 표시한다', (tester) async {
    await _open(tester);
    await tester.tap(_field('performDate'));
    await tester.pumpAndSettle();
    for (var month = 0; month < 12; month++) {
      await tester.tap(find.byKey(const ValueKey('concertDate_next')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('concertDate_2027-12-20')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertDate_confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();

    final change = tester
        .widget<ShowConfirmPopup>(find.byType(ShowConfirmPopup))
        .details
        .single
        .value;
    expect(change, contains('2026'));
    expect(change, contains('2027'));
  });

  testWidgets('대관비를 한 자리씩 입력해도 다섯 자리 정수를 그대로 저장한다', (tester) async {
    final repository = FakeConcertEditRepository();
    await _open(tester, repository: repository);
    await tester.enterText(_field('rentalFee'), '');
    for (final digit in '50000'.split('')) {
      final current = _text(tester, 'rentalFee').controller!.text;
      await tester.enterText(_field('rentalFee'), '$current$digit');
      await tester.pump();
    }

    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    expect(find.byType(ShowConfirmPopup), findsOneWidget);
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();

    expect((await repository.fetchDetail(12)).rentalFee, 50000);
  });

  testWidgets('결과 미확인 화면은 입력을 막고 같은 버튼으로 PUT 없이 재확인한다', (tester) async {
    var writes = 0;
    await _open(
      tester,
      edits: _Edits(() async {
        writes++;
        throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
      }),
    );
    await _saveTitle(tester, '확인할 제목');
    await tester.tap(_dialogButton());
    await tester.pumpAndSettle();
    expect(_text(tester, 'title').enabled, isFalse);
    expect(_save(tester).onPressed, isNotNull);

    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();

    expect(writes, 1);
    expect(find.byType(ShowConfirmPopup), findsNothing);
    expect(find.byType(AppDialog), findsOneWidget);
  });

  testWidgets('충돌 재조회가 끝나기 전에는 이전 폼을 다시 편집할 수 없다', (tester) async {
    final details = _HeldRefetch();
    await _open(
      tester,
      details: details,
      edits: _Edits(() async {
        throw const ConcertEditFailure(ConcertEditFailureReason.conflict);
      }),
    );
    await tester.enterText(_field('title'), '내 수정');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pump();
    await details.requested.future.timeout(const Duration(seconds: 5));

    expect(_field('title'), findsNothing);
    details.response.complete(_sample.copyWith(title: '최신 제목', version: 4));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton());
    await tester.pumpAndSettle();

    expect(_text(tester, 'title').controller!.text, '최신 제목');
  });

  testWidgets('같은 version의 다른 공연으로 바꾸면 캐시된 상세로 폼을 다시 만든다', (tester) async {
    final repository = FakeConcertEditRepository(
      concerts: [
        _sample,
        _sample.copyWith(concertId: 27, title: '다른 공연'),
      ],
    );
    await _open(tester, repository: repository);
    await tester.enterText(_field('title'), '이전 공연의 입력');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ConcertEditView)),
    );
    final cached = container.listen(concertDetailProvider(27), (_, _) {});
    addTearDown(cached.close);
    await container.read(concertDetailProvider(27).future);

    await _open(tester, repository: repository, concertId: 27);

    expect(_text(tester, 'title').controller!.text, '다른 공연');
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('대관비의 소수점과 부호를 지워 다른 금액으로 저장하지 않는다', (tester) async {
    final repository = FakeConcertEditRepository();
    await _open(tester, repository: repository);
    for (final input in ['500,000.00', '-100']) {
      await tester.enterText(_field('rentalFee'), input);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
      await tester.pumpAndSettle();
      expect(find.byType(ShowConfirmPopup), findsNothing);
      expect(
        find.byKey(const ValueKey('concertEdit_rentalFee_error')),
        findsOneWidget,
      );
      expect((await repository.fetchDetail(12)).rentalFee, _sample.rentalFee);
    }
  });

  testWidgets('다른 경로 위에서 끝난 저장은 복귀 후에만 한 번 완료 처리한다', (tester) async {
    final response = Completer<void>();
    final callbacks = await _open(tester, edits: _Edits(() => response.future));
    await _saveTitle(tester, '새 제목', waitForSave: false);
    final navigator = Navigator.of(
      tester.element(find.byType(ConcertEditView)),
    );
    final covered = navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold(key: ValueKey('cover'))),
    );
    await tester.pumpAndSettle();

    response.complete();
    await tester.pumpAndSettle();
    expect(callbacks.saved, 0);
    navigator.pop();
    await tester.pumpAndSettle();
    await covered;

    expect(callbacks.saved, 1);
  });

  testWidgets('다른 경로 위에서 끝난 실패 안내는 편집 화면 복귀 후에만 보인다', (tester) async {
    final response = Completer<void>();
    await _open(
      tester,
      edits: _Edits(() async {
        await response.future;
        throw const ConcertEditFailure(ConcertEditFailureReason.forbidden);
      }),
    );
    await _saveTitle(tester, '새 제목', waitForSave: false);
    final navigator = Navigator.of(
      tester.element(find.byType(ConcertEditView)),
    );
    final covered = navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold(key: ValueKey('cover'))),
    );
    await tester.pumpAndSettle();

    response.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    navigator.pop();
    await tester.pumpAndSettle();
    await covered;

    expect(find.byType(AppDialog), findsOneWidget);
  });

  testWidgets('상세 값으로 입력칸을 채우고, 바꾸기 전에는 저장할 수 없다', (tester) async {
    await _open(tester);

    expect(_text(tester, 'title').controller!.text, _sample.title);
    expect(
      _text(tester, 'performDate').controller!.text,
      concertDateLabel(_sample.performDate!),
    );
    expect(_text(tester, 'place').controller!.text, _sample.place);
    expect(_text(tester, 'address').controller!.text, _sample.address);
    expect(_text(tester, 'rentalFee').controller!.text, '500,000');
    // 상세의 시간이 미정(null)이라 체크된 채로 시작하고 입력칸은 꺼져 있다.
    expect(tester.widget<AppCheckbox>(_undecided('공연 시간')).checked, isTrue);
    expect(
      tester
          .widget<AppDropdown>(
            find.byKey(const ValueKey('concertEdit_startTime')),
          )
          .onTap,
      isNull,
    );
    expect(
      tester
          .widget<AppDropdown>(
            find.byKey(const ValueKey('concertEdit_endTime')),
          )
          .onTap,
      isNull,
    );
    expect(
      tester
          .widget<AppChip>(find.byKey(const ValueKey('concertEdit_genre_ROCK')))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<AppChip>(
            find.byKey(const ValueKey('concertEdit_genre_METAL')),
          )
          .selected,
      isFalse,
    );
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('장르명만 변경하면 확인 팝업에 전후 이름이 보이고 상세에 저장된다', (tester) async {
    final repository = FakeConcertEditRepository(
      concerts: [
        _sample.copyWith(genres: ['INDIE', 'ETC'], genreCustomName: '퓨전'),
      ],
    );
    final callbacks = await _open(tester, repository: repository);
    expect(_text(tester, 'genreCustomName').controller!.text, '퓨전');
    expect(_save(tester).onPressed, isNull);

    await tester.enterText(_field('genreCustomName'), '시티팝');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    final row = tester
        .widget<ShowConfirmPopup>(find.byType(ShowConfirmPopup))
        .details
        .single;
    expect(row.value, contains('퓨전'));
    expect(row.value, contains('시티팝'));
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    expect(callbacks.saved, 1);
    final saved = await repository.fetchDetail(12);
    expect(saved.genreCustomName, '시티팝');
    expect(saved.version, _sample.version + 1);
  });

  testWidgets('기타 장르명 없이 저장을 시도하면 입력을 안내하고 해제하면 이름도 비운다', (tester) async {
    final repository = FakeConcertEditRepository(
      concerts: [
        _sample.copyWith(genres: ['ROCK', 'ETC']),
      ],
    );
    await _open(tester, repository: repository);
    await tester.enterText(_field('title'), '새 제목');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    expect(find.byType(ShowConfirmPopup), findsNothing);
    expect(
      find.byKey(const ValueKey('concertEdit_genreCustomName_error')),
      findsOneWidget,
    );

    final etc = find.byKey(const ValueKey('concertEdit_genre_ETC'));
    await tester.enterText(_field('genreCustomName'), '시티팝');
    await tester.tap(etc);
    await tester.pump();
    expect(_field('genreCustomName'), findsNothing);
    await tester.tap(etc);
    await tester.pump();
    expect(_text(tester, 'genreCustomName').controller!.text, isEmpty);
    await tester.tap(etc);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    final saved = await repository.fetchDetail(12);
    expect(saved.genres, ['ROCK']);
    expect(saved.genreCustomName, isNull);
  });

  testWidgets('제목을 바꾸고 확인 팝업에서 수정하면 저장하고 onSaved를 부른다', (tester) async {
    final repository = FakeConcertEditRepository();
    final callbacks = await _open(tester, repository: repository);

    await tester.enterText(_field('title'), '새 제목');
    await tester.pump();
    expect(_save(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    final popup = tester.widget<ShowConfirmPopup>(
      find.byType(ShowConfirmPopup),
    );
    expect(popup.details.single.value, contains('새 제목'));
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();

    expect(callbacks.saved, 1);
    final saved = await repository.fetchDetail(12);
    expect((saved.title, saved.version), ('새 제목', _sample.version + 1));
  });

  testWidgets('확인 팝업에서 취소하면 저장하지 않고 입력을 그대로 둔다', (tester) async {
    final repository = FakeConcertEditRepository();
    final callbacks = await _open(tester, repository: repository);

    await tester.enterText(_field('title'), '새 제목');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().first);
    await tester.pumpAndSettle();

    expect(callbacks.saved, 0);
    expect((await repository.fetchDetail(12)).version, _sample.version);
    expect(_text(tester, 'title').controller!.text, '새 제목');
  });

  testWidgets('잘못된 입력은 칸 아래 오류를 보이고 확인 팝업 없이 멈춘다', (tester) async {
    final repository = FakeConcertEditRepository();
    await _open(tester, repository: repository);

    await tester.enterText(_field('title'), '   ');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();

    expect(find.byType(ShowConfirmPopup), findsNothing);
    expect(
      find.byKey(const ValueKey('concertEdit_title_error')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<AppTextField>(find.byKey(const ValueKey('concertEdit_title')))
          .invalid,
      isTrue,
    );
    expect((await repository.fetchDetail(12)).version, _sample.version);

    await tester.enterText(_field('title'), '고친 제목');
    await tester.pump();
    expect(find.byKey(const ValueKey('concertEdit_title_error')), findsNothing);
  });

  testWidgets('키보드 없이 시각을 고르며 하나만 선택하면 저장을 막는다', (tester) async {
    await _open(tester);

    await tester.tap(_undecided('공연 시간'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_startTime')));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.byKey(const ValueKey('appTime_confirm')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AppDropdown>(
            find.byKey(const ValueKey('concertEdit_startTime')),
          )
          .value,
      isNotNull,
    );
    expect(
      tester
          .widget<AppDropdown>(
            find.byKey(const ValueKey('concertEdit_endTime')),
          )
          .value,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('concertEdit_time_error')),
      findsOneWidget,
    );
    expect(find.byType(ShowConfirmPopup), findsNothing);
  });

  testWidgets('같은 시간 선택기로 공연 시작과 자정 이후 종료를 골라 초 단위 서버 형식으로 저장한다', (
    tester,
  ) async {
    final repository = FakeConcertEditRepository(concerts: [_sample]);
    await _open(tester, repository: repository);
    await tester.tap(_undecided('공연 시간'));
    await tester.pumpAndSettle();
    Future<void> setTime(String name, int hour, int minute) async {
      final field = find.byKey(ValueKey('concertEdit_$name'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      for (final (key, value) in [('hour', hour), ('minute', minute)]) {
        final wheel = tester.widget<CupertinoPicker>(
          find.byKey(ValueKey('appTime_$key')),
        );
        wheel.scrollController!.jumpToItem(value);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('appTime_confirm')));
      await tester.pumpAndSettle();
    }

    await setTime('startTime', 22, 17);
    await setTime('endTime', 0, 5);
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    final updated = await repository.fetchDetail(12);
    expect(updated.startTime, '22:17:00');
    expect(updated.endTime, '00:05:00');
  });

  testWidgets('미정을 켜면 칸을 끄되 값은 남기고, 저장하면 null을 보낸다', (tester) async {
    final repository = FakeConcertEditRepository();
    await _open(tester, repository: repository);

    await tester.tap(_undecided('전체 대관비'));
    await tester.pump();
    expect(_text(tester, 'rentalFee').enabled, isFalse);
    expect(_text(tester, 'rentalFee').controller!.text, '500,000');

    await tester.tap(_undecided('전체 대관비'));
    await tester.pump();
    expect(_text(tester, 'rentalFee').enabled, isTrue);
    expect(_save(tester).onPressed, isNull);

    await tester.tap(_undecided('전체 대관비'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();

    expect((await repository.fetchDetail(12)).rentalFee, isNull);
  });

  testWidgets('날짜 칸을 누르면 달력이 열리고 고른 날짜가 들어간다', (tester) async {
    await _open(tester);

    await tester.tap(_field('performDate'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('concertDate_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('concertDate_2026-12-24')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('concertDate_confirm')));
    await tester.pumpAndSettle();

    expect(
      _text(tester, 'performDate').controller!.text,
      concertDateLabel('2026-12-24'),
    );
    expect(_save(tester).onPressed, isNotNull);
  });

  testWidgets('주최 대표자가 아니면 삭제를 표시하지 않고 모집 팀 수를 바꿀 수 없다', (tester) async {
    await _open(tester);
    expect(find.byKey(const ValueKey('concert_delete')), findsNothing);

    expect(_stepperButtons(), findsNWidgets(2));
    expect(
      tester.widgetList<IconButton>(_stepperButtons()).map((b) => b.onPressed),
      everyElement(isNull),
    );
  });

  testWidgets('주최 대표자는 합류한 팀 수까지만 줄이고 늘린 값을 저장한다', (tester) async {
    final repository = FakeConcertEditRepository(
      concerts: [
        _sample.copyWith(
          recruitTeamCount: 1,
          myPermissions: const ConcertPermissions(
            isHostLeader: true,
            isTeamLeader: true,
          ),
        ),
      ],
    );
    await _open(tester, repository: repository);
    final buttons = tester.widgetList<IconButton>(_stepperButtons()).toList();
    // 합류 1팀이라 1팀보다 줄일 수 없다.
    expect(buttons.first.onPressed, isNull);
    expect(buttons.last.onPressed, isNotNull);

    await tester.tap(_stepperButtons().last);
    await tester.pump();
    expect(
      tester
          .widget<AppStepper>(
            find.byKey(const ValueKey('concertEdit_recruitTeamCount')),
          )
          .valueLabel,
      contains('2'),
    );
    await tester.tap(find.byKey(const ValueKey('concertEdit_save')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();

    expect((await repository.fetchDetail(12)).recruitTeamCount, 2);
  });

  testWidgets('바꾼 뒤 닫으면 나가기 팝업을 띄우고, 계속 수정이면 남고 나가기면 닫는다', (tester) async {
    final callbacks = await _open(tester);
    await tester.enterText(_field('title'), '새 제목');
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('concertEdit_close')));
    await tester.pumpAndSettle();
    expect(find.byType(ShowConfirmPopup), findsOneWidget);
    await tester.tap(_popupButtons().first);
    await tester.pumpAndSettle();
    expect(find.byType(ShowConfirmPopup), findsNothing);
    expect(callbacks.closed, 0);

    await tester.tap(find.byKey(const ValueKey('concertEdit_close')));
    await tester.pumpAndSettle();
    await tester.tap(_popupButtons().last);
    await tester.pumpAndSettle();
    expect(callbacks.closed, 1);
  });

  testWidgets('바꾸지 않았으면 팝업 없이 바로 닫는다', (tester) async {
    final callbacks = await _open(tester);

    await tester.tap(find.byKey(const ValueKey('concertEdit_close')));
    await tester.pumpAndSettle();

    expect(find.byType(ShowConfirmPopup), findsNothing);
    expect(callbacks.closed, 1);
  });

  testWidgets('다른 멤버가 먼저 수정했으면 안내하고 최신 상세로 다시 채운다', (tester) async {
    final repository = FakeConcertEditRepository();
    final callbacks = await _open(tester, repository: repository);
    // 화면을 연 뒤 다른 멤버가 먼저 저장했다.
    await repository.update(
      12,
      ConcertUpdate.fromDetail(_sample).copyWith(title: '다른 멤버 제목'),
    );

    await _saveTitle(tester, '내 제목');

    expect(find.byType(AppDialog), findsOneWidget);
    expect(callbacks.saved, 0);
    await tester.tap(_dialogButton());
    await tester.pumpAndSettle();
    expect(_text(tester, 'title').controller!.text, '다른 멤버 제목');
  });

  testWidgets('저장하려는데 참여 팀 멤버가 아니면 안내 뒤 이전 화면으로 간다', (tester) async {
    final callbacks = await _open(
      tester,
      edits: _Edits(
        () async =>
            throw const ConcertEditFailure(ConcertEditFailureReason.forbidden),
      ),
    );

    await _saveTitle(tester, '새 제목');
    expect(find.byType(AppDialog), findsOneWidget);
    await tester.tap(_dialogButton());
    await tester.pumpAndSettle();

    expect(callbacks.closed, 1);
    expect(callbacks.saved, 0);
  });

  testWidgets('서버가 입력칸 문제로 거절하면 그 칸 아래에 서버 문구를 보인다', (tester) async {
    await _open(
      tester,
      edits: _Edits(
        () async => throw const ConcertEditFailure(
          ConcertEditFailureReason.invalid,
          issues: {ConcertEditField.title: ConcertEditIssue.rejected},
          serverReasons: {ConcertEditField.title: '서버 사유'},
        ),
      ),
    );

    await _saveTitle(tester, '새 제목');

    expect(find.byType(AppDialog), findsNothing);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('concertEdit_title_error')),
    );
    expect(error.data, '서버 사유');
  });

  testWidgets('저장 중에는 입력과 닫기를 막고 버튼은 진행 중으로 보인다', (tester) async {
    final response = Completer<void>();
    final callbacks = await _open(tester, edits: _Edits(() => response.future));

    await _saveTitle(tester, '새 제목', waitForSave: false);

    expect(_save(tester).loading, isTrue);
    expect(tester.widget<ImageInput>(find.byType(ImageInput)).onTap, isNull);
    expect(_text(tester, 'title').enabled, isFalse);
    expect(
      tester
          .widget<AppIconButton>(
            find.byKey(const ValueKey('concertEdit_close')),
          )
          .onPressed,
      isNull,
    );
    response.complete();
    await tester.pumpAndSettle();
    expect(callbacks.saved, 1);
  });

  testWidgets('공연이 없거나 참여하지 않은 공연이면 안내하고 이전 화면으로 보낸다', (tester) async {
    for (final error in const [
      ApiException(statusCode: 404, code: 'CONCERT_001'),
      ApiException(statusCode: 403, code: 'AUTH_005'),
    ]) {
      final callbacks = await _open(tester, details: _Details(error));

      expect(find.byKey(const ValueKey('concertEdit_title')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('concertEdit_loadAction')));
      await tester.pumpAndSettle();
      expect(callbacks.closed, 1, reason: '${error.code}');
    }
  });

  testWidgets('그 밖의 이유로 상세를 읽지 못하면 다시 시도로 다시 읽는다', (tester) async {
    // Error는 공용 조회가 자동 재시도하지 않아 바로 실패 화면이 된다.
    final details = _Details(StateError('응답 해석 실패'));
    final callbacks = await _open(tester, details: details);
    expect(find.byKey(const ValueKey('concertEdit_title')), findsNothing);

    details.error = null;
    await tester.tap(find.byKey(const ValueKey('concertEdit_loadAction')));
    await tester.pumpAndSettle();

    expect(callbacks.closed, 0);
    expect(_text(tester, 'title').controller!.text, _sample.title);
  });

  testWidgets('320 폭에서도 넘치지 않는다', (tester) async {
    await _open(tester, width: 320);

    expect(tester.takeException(), isNull);
  });
}
