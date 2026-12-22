import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/performances/data/repositories/concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_edit_failure.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/concert_update.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_edit_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_poster_picker_provider.dart';
import 'package:highfive/features/performances/presentation/view_models/concert_edit_view_model.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/models/upload_failure.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/features/uploads/models/uploaded_file.dart';

const _sample = FakeConcertRepository.sample;
final _update = ConcertUpdate.fromDetail(_sample).copyWith(title: '새 제목');

const _poster = PickedPhoto(
  path: '/album/selected.png',
  sizeBytes: 42,
  contentType: 'image/png',
);
const _posterUrl = 'https://cdn.example/concerts/selected.png';

class _Uploads implements UploadRepository {
  _Uploads(this.respond);

  final Future<String> Function(String path) respond;
  final paths = <String>[];
  final started = Completer<void>();

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) {
    paths.add(path);
    if (!started.isCompleted) started.complete();
    return respond(path);
  }

  @override
  Future<UploadedFile> upload({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) => throw UnimplementedError();
}

/// 서버의 공연 상세. 다른 멤버의 수정·조회 실패를 바꿔 끼운다.
class _Details implements ConcertRepository {
  ConcertDetail detail = _sample;
  Object? error;
  int fetches = 0;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    fetches++;
    if (error case final error?) throw error;
    return detail;
  }
}

class _HeldConfirmation extends _Details {
  final requested = Completer<void>();
  final response = Completer<ConcertDetail>();

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    if (fetches < 2) return super.fetchDetail(concertId);
    fetches++;
    if (!requested.isCompleted) requested.complete();
    return response.future;
  }
}

/// 저장 요청. [respond]가 서버 처리와 응답을 흉내 낸다.
class _Edits implements ConcertEditRepository {
  _Edits(this.respond);

  final Future<void> Function(ConcertUpdate update) respond;
  final calls = <ConcertUpdate>[];
  final started = Completer<void>();

  @override
  Future<void> update(int concertId, ConcertUpdate update) {
    calls.add(update);
    if (!started.isCompleted) started.complete();
    return respond(update);
  }
}

/// 상세를 한 번 읽은 수정 화면 상태 (공연 페이지에서 들어온 경우와 같다).
Future<ProviderContainer> _open(
  _Details details,
  _Edits edits, {
  UploadRepository? uploads,
  bool previewOnly = false,
}) async {
  final container = ProviderContainer(
    overrides: [
      concertRepositoryProvider.overrideWithValue(details),
      concertEditRepositoryProvider.overrideWithValue(edits),
      if (uploads != null)
        concertPosterUploadRepositoryProvider.overrideWithValue(uploads),
      if (previewOnly)
        concertPosterPreviewOnlyProvider(12).overrideWithValue(true),
    ],
  );
  addTearDown(container.dispose);
  final detail = container.listen(concertDetailProvider(12), (_, _) {});
  final edit = container.listen(concertEditProvider(12), (_, _) {});
  addTearDown(detail.close);
  addTearDown(edit.close);
  await container.read(concertDetailProvider(12).future);
  return container;
}

ConcertEditViewModel _viewModel(ProviderContainer container) =>
    container.read(concertEditProvider(12).notifier);

ConcertEditState _state(ProviderContainer container) =>
    container.read(concertEditProvider(12));

void main() {
  test('포스터 업로드 실패는 수정 요청을 보내지 않고 재시도에서 새 주소로 저장한다', () async {
    var failed = true;
    final uploads = _Uploads((_) async {
      if (failed) throw const UploadFailure(UploadFailureReason.network);
      return _posterUrl;
    });
    final edits = _Edits((_) async {});
    final container = await _open(_Details(), edits, uploads: uploads);

    await _viewModel(container).save(_update, poster: _poster);
    expect(_state(container).status, ConcertEditStatus.editing);
    expect(
      _state(container).failure?.reason,
      ConcertEditFailureReason.posterUpload,
    );
    expect(edits.calls, isEmpty);
    failed = false;
    await _viewModel(container).save(_update, poster: _poster);

    expect(uploads.paths, [_poster.path, _poster.path]);
    expect(edits.calls, [_update.copyWith(posterImageUrl: _posterUrl)]);
    expect(_state(container).status, ConcertEditStatus.saved);
  });

  test('저장 응답을 잃으면 포스터 주소까지 같은 상세를 확인하고 다시 업로드하지 않는다', () async {
    final details = _Details();
    final uploads = _Uploads((_) async => _posterUrl);
    final edits = _Edits((_) async {
      throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
    });
    final container = await _open(details, edits, uploads: uploads);
    await _viewModel(container).save(_update, poster: _poster);
    expect(_state(container).status, ConcertEditStatus.unconfirmed);
    details.detail = _sample.copyWith(
      title: _update.title,
      version: _update.version + 1,
      posterImageUrl: _posterUrl,
    );

    await _viewModel(container).recheck();

    expect(_state(container).status, ConcertEditStatus.saved);
    expect(edits.calls, [_update.copyWith(posterImageUrl: _posterUrl)]);
    expect(uploads.paths, [_poster.path]);
  });

  test('업로드 중 중복 저장을 막고 수정 화면이 교체되면 늦은 주소로 PUT하지 않는다', () async {
    final lateUrl = Completer<String>();
    final uploads = _Uploads((_) => lateUrl.future);
    final edits = _Edits((_) async {});
    final container = await _open(_Details(), edits, uploads: uploads);
    final saving = _viewModel(container).save(_update, poster: _poster);
    await uploads.started.future;
    await _viewModel(container).save(_update, poster: _poster);

    container.invalidate(concertEditProvider(12));
    expect(_state(container).status, ConcertEditStatus.editing);
    lateUrl.complete(_posterUrl);
    await saving;

    expect(uploads.paths, [_poster.path]);
    expect(edits.calls, isEmpty);
    expect(_state(container).failure, isNull);
  });

  test('로컬 예시 공연은 포스터 업로드 없이 원래 주소와 수정된 정보를 저장한다', () async {
    final uploads = _Uploads((_) async => _posterUrl);
    final edits = _Edits((_) async {});
    final container = await _open(
      _Details(),
      edits,
      uploads: uploads,
      previewOnly: true,
    );
    final update = _update.copyWith(
      posterImageUrl: 'https://cdn.example/previous.png',
    );

    await _viewModel(container).save(update, poster: _poster);

    expect(edits.calls, [update]);
    expect(uploads.paths, isEmpty);
  });

  test('수정 화면을 연 뒤 종료된 공연은 최신 상세 조회만 하고 PUT을 보내지 않는다', () async {
    final details = _Details();
    final edits = _Edits((_) async {});
    final container = await _open(details, edits);
    details.detail = _sample.copyWith(status: ConcertStatus.ended);

    await _viewModel(container).save(_update);

    expect(edits.calls, isEmpty);
    expect(_state(container).failure?.reason, ConcertEditFailureReason.ended);
    expect(
      (await container.read(concertDetailProvider(12).future)).status,
      ConcertStatus.ended,
    );
  });

  test('저장 전 상태 조회에 실패하면 쓰기 없이 입력으로 돌아가 다시 시도한다', () async {
    final details = _Details();
    final edits = _Edits((_) async {});
    final container = await _open(details, edits);
    details.error = const NetworkException();
    await _viewModel(container).save(_update);
    expect(edits.calls, isEmpty);
    expect(_state(container).failure?.reason, ConcertEditFailureReason.failed);
    details.error = null;
    await _viewModel(container).save(_update);
    expect(edits.calls, [_update]);
  });

  test('provider 재빌드 전에 시작한 결과 확인 GET도 새 상태를 바꾸지 않는다', () async {
    final details = _HeldConfirmation();
    final container = await _open(
      details,
      _Edits((_) async {
        throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
      }),
    );
    final saving = _viewModel(container).save(_update);
    await details.requested.future.timeout(const Duration(seconds: 5));

    container.invalidate(concertEditProvider(12));
    expect(_state(container).status, ConcertEditStatus.editing);
    details.response.complete(
      _sample.copyWith(title: _update.title, version: 4),
    );
    await saving;

    expect(_state(container).status, ConcertEditStatus.editing);
    expect(_state(container).failure, isNull);
  });

  test('provider를 재빌드한 뒤 이전 저장의 응답은 새 상태에 전달하지 않는다', () async {
    final details = _Details();
    final response = Completer<void>();
    final edits = _Edits((_) => response.future);
    final container = await _open(details, edits);
    final saving = _viewModel(container).save(_update);
    await edits.started.future;
    container.invalidate(concertEditProvider(12));
    expect(_state(container).status, ConcertEditStatus.editing);
    response.completeError(
      const ConcertEditFailure(ConcertEditFailureReason.forbidden),
    );
    await saving;

    expect(_state(container).failure, isNull);
    expect(_state(container).status, ConcertEditStatus.editing);
  });

  test('상세가 새 version으로 갱신되어도 최초 PUT 본문으로 결과를 확인한다', () async {
    final details = _Details();
    final edits = _Edits((_) async {
      throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
    });
    final container = await _open(details, edits);
    await _viewModel(container).save(_update);
    details.detail = _sample.copyWith(title: _update.title, version: 4);
    container.invalidate(concertDetailProvider(12));
    final reloaded = await container.read(concertDetailProvider(12).future);

    await _viewModel(container).save(ConcertUpdate.fromDetail(reloaded));

    expect(_state(container).status, ConcertEditStatus.saved);
    expect(edits.calls, hasLength(1));
  });

  test('저장에 성공하면 saved가 되고 공용 상세를 다시 읽는다', () async {
    final details = _Details();
    final edits = _Edits((update) async {
      details.detail = _sample.copyWith(title: update.title, version: 4);
    });
    final container = await _open(details, edits);

    await _viewModel(container).save(_update);

    expect(_state(container).status, ConcertEditStatus.saved);
    expect(edits.calls, [_update]);
    expect((await container.read(concertDetailProvider(12).future)).version, 4);
    expect(details.fetches, 3);
  });

  test('저장 중에 다시 눌러도, 저장한 뒤에 다시 눌러도 한 번만 보낸다', () async {
    final details = _Details();
    final response = Completer<void>();
    final edits = _Edits((_) => response.future);
    final container = await _open(details, edits);

    final first = _viewModel(container).save(_update);
    expect(_state(container).status, ConcertEditStatus.saving);
    await _viewModel(container).save(_update);
    response.complete();
    await first;
    await _viewModel(container).save(_update);

    expect(_state(container).status, ConcertEditStatus.saved);
    expect(edits.calls, hasLength(1));
  });

  test('다른 멤버가 먼저 수정했으면 충돌을 알리고 최신 상세를 다시 읽는다', () async {
    final details = _Details();
    final edits = _Edits((_) async {
      details.detail = _sample.copyWith(title: '다른 멤버', version: 5);
      throw const ConcertEditFailure(ConcertEditFailureReason.conflict);
    });
    final container = await _open(details, edits);

    await _viewModel(container).save(_update);

    final state = _state(container);
    expect(state.status, ConcertEditStatus.editing);
    expect(state.failure?.reason, ConcertEditFailureReason.conflict);
    expect((await container.read(concertDetailProvider(12).future)).version, 5);
  });

  test('입력 오류는 상세를 다시 읽지 않고 실패만 남겨 다시 저장할 수 있게 한다', () async {
    final details = _Details();
    final edits = _Edits(
      (_) async =>
          throw const ConcertEditFailure(ConcertEditFailureReason.invalid),
    );
    final container = await _open(details, edits);

    await _viewModel(container).save(_update);

    expect(_state(container).status, ConcertEditStatus.editing);
    expect(_state(container).failure?.reason, ConcertEditFailureReason.invalid);
    expect(details.fetches, 2);
  });

  for (final reason in [
    ConcertEditFailureReason.forbidden,
    ConcertEditFailureReason.missing,
  ]) {
    test('PUT $reason 뒤에는 이전 상세를 확정값으로 쓰지 않고 GET으로 다시 확인한다', () async {
      final details = _HeldConfirmation();
      final edits = _Edits((_) async => throw ConcertEditFailure(reason));
      final container = await _open(details, edits);
      final provider = concertDetailProvider(12);
      await _viewModel(container).save(_update);
      final next = container.read(provider.future);
      expect(container.read(provider).isReloading, isTrue);
      final error = reason == ConcertEditFailureReason.missing
          ? const ApiException(statusCode: 404, code: 'CONCERT_001')
          : const ApiException(statusCode: 403, code: 'AUTH_005');
      details.response.completeError(error);
      await expectLater(next, throwsA(same(error)));
      expect(edits.calls, hasLength(1));
    });
  }

  group('응답을 받지 못하면 상세의 version으로 저장 여부를 가린다', () {
    test('결과 미확인 상태에서 다시 누르면 PUT 없이 GET으로만 확인한다', () async {
      final details = _Details();
      final edits = _Edits((_) async {
        throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
      });
      final container = await _open(details, edits);
      await _viewModel(container).save(_update);
      expect(_state(container).status, ConcertEditStatus.unconfirmed);
      details.detail = _sample.copyWith(title: _update.title, version: 4);

      await _viewModel(container).save(_update);

      expect(edits.calls, hasLength(1));
      expect(_state(container).status, ConcertEditStatus.saved);
    });

    Future<ConcertEditState> saveUnconfirmed(
      void Function(_Details details) serverAfter,
    ) async {
      final details = _Details();
      final edits = _Edits((_) async {
        serverAfter(details);
        throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
      });
      final container = await _open(details, edits);
      await _viewModel(container).save(_update);
      return _state(container);
    }

    test('version을 한 번 그대로 읽어도 처리 중일 수 있어 미확인으로 남긴다', () async {
      final state = await saveUnconfirmed((_) {});

      expect(state.status, ConcertEditStatus.unconfirmed);
      expect(state.failure?.reason, ConcertEditFailureReason.unconfirmed);
    });

    test('보낸 내용으로 version이 올랐으면 저장된 것으로 본다', () async {
      final state = await saveUnconfirmed(
        (details) =>
            details.detail = _sample.copyWith(title: _update.title, version: 4),
      );

      expect(state.status, ConcertEditStatus.saved);
    });

    test('다른 내용으로 version이 올랐으면 충돌로 본다', () async {
      final state = await saveUnconfirmed(
        (details) =>
            details.detail = _sample.copyWith(title: '다른 멤버', version: 4),
      );

      expect(state.failure?.reason, ConcertEditFailureReason.conflict);
    });

    test('버전이 올라도 직접 입력한 장르명만 다르면 충돌로 처리한다', () async {
      final details = _Details()
        ..detail = _sample.copyWith(genres: ['ETC'], genreCustomName: '퓨전');
      final sent = ConcertUpdate.fromDetail(details.detail)
          .copyWith(genreCustomName: '시티팝');
      final edits = _Edits((_) async {
        details.detail = details.detail.copyWith(
          genreCustomName: '블루스',
          version: sent.version + 1,
        );
        throw const ConcertEditFailure(ConcertEditFailureReason.unconfirmed);
      });
      final container = await _open(details, edits);
      await _viewModel(container).save(sent);
      expect(
        _state(container).failure?.reason,
        ConcertEditFailureReason.conflict,
      );
      expect(edits.calls, hasLength(1));
    });

    test('상세도 읽지 못하면 확인하지 못했다고 남긴다', () async {
      final state = await saveUnconfirmed(
        (details) => details.error = const NetworkException(),
      );

      expect(state.status, ConcertEditStatus.unconfirmed);
      expect(state.failure?.reason, ConcertEditFailureReason.unconfirmed);
    });

    test('상세 해석이 실패해도 저장 중에 갇히지 않고 미확인으로 남긴다', () async {
      final state = await saveUnconfirmed(
        (details) => details.error = const FormatException('잘못된 상세 응답'),
      );

      expect(state.failure?.reason, ConcertEditFailureReason.unconfirmed);
      expect(state.status, isNot(ConcertEditStatus.saving));
    });

    test('그 사이 공연이 지워졌으면 공연 없음으로 알린다', () async {
      final state = await saveUnconfirmed(
        (details) => details.error = const ApiException(
          statusCode: 404,
          code: 'CONCERT_001',
        ),
      );

      expect(state.failure?.reason, ConcertEditFailureReason.missing);
    });
  });

  test('화면이 닫힌 뒤 도착한 응답은 상세를 건드리지 않는다', () async {
    final details = _Details();
    final response = Completer<void>();
    final edits = _Edits((_) => response.future);
    final container = ProviderContainer(
      overrides: [
        concertRepositoryProvider.overrideWithValue(details),
        concertEditRepositoryProvider.overrideWithValue(edits),
      ],
    );
    addTearDown(container.dispose);
    final detail = container.listen(concertDetailProvider(12), (_, _) {});
    addTearDown(detail.close);
    await container.read(concertDetailProvider(12).future);
    final edit = container.listen(concertEditProvider(12), (_, _) {});
    final saving = container
        .read(concertEditProvider(12).notifier)
        .save(_update);

    await edits.started.future;
    edit.close();
    await container.pump();
    response.complete();
    await saving;

    expect(details.fetches, 2);
  });
}
