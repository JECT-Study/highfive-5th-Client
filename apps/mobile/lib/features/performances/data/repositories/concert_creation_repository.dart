import 'dart:async';

import '../../../../core/error/app_exception.dart';
import '../../models/concert_creation_failure.dart';
import '../../models/concert_draft.dart';
import '../../models/concert_genre.dart';
import '../../models/host_band.dart';
import '../dto/concert_create_dto.dart';
import '../services/concert_creation_service.dart';
import 'host_band_repository.dart';
import 'local_concert_creation_repository.dart';

/// 합동공연을 만든다. 서버 오류는 [ConcertCreationFailure]로 바꿔 던진다.
///
/// 결과 조회·멱등성 키 계약이 없어 실패한 요청을 스스로 다시 보내지 않는다. 다시 보낼지는 화면이 이유를 보고 정한다.
class ConcertCreationRepository {
  ConcertCreationRepository({LocalConcertCreationRepository? local})
    : _service = null,
      _hostBands = null,
      _local = local ?? LocalConcertCreationRepository();

  ConcertCreationRepository.remote(
    ConcertCreationService service,
    RemoteHostBandRepository hostBands,
  ) : _service = service,
      _hostBands = hostBands,
      _local = null;

  final ConcertCreationService? _service;
  final RemoteHostBandRepository? _hostBands;
  final LocalConcertCreationRepository? _local;
  final _unconfirmedBands = <int>{};
  final _inFlight = <int, Completer<void>>{};

  void clearSession() {
    _hostBands?.clearSession();
    _local?.clear();
    for (final request in _inFlight.values) {
      if (!request.isCompleted) request.complete();
    }
    _inFlight.clear();
    _unconfirmedBands.clear();
  }

  ConcertCreationFailureReason? blockReasonFor(HostBand band) {
    if (band.isFixture && _local != null) return null;
    if (_service == null) return ConcertCreationFailureReason.unavailable;
    if (_hostBands?.confirms(band) != true) {
      return ConcertCreationFailureReason.forbidden;
    }
    if (_unconfirmedBands.contains(band.id) || _inFlight.containsKey(band.id)) {
      return ConcertCreationFailureReason.uncertain;
    }
    return null;
  }

  /// [band]를 주최 팀으로 [draft] 공연을 만들고 공연 ID를 돌려준다. [draft]는 검증을 통과한 값이다.
  /// [abandoned]가 끝나면 보내는 중인 요청을 취소한다 (화면이 닫힘·로그아웃).
  Future<int> create(
    HostBand band,
    ConcertDraft draft, {
    Future<void>? abandoned,
    String? posterImageUrl,
  }) async {
    if (blockReasonFor(band) case final reason?) {
      throw ConcertCreationFailure(reason);
    }
    if (band.isFixture) return _local!.create(band, draft);
    final address = draft.venue?.address.trim();
    final coordinates = draft.venue?.coordinates;
    final request = ConcertCreateRequestDto(
      bandId: band.id,
      title: draft.title.trim(),
      genres: [
        for (final genre in ConcertGenre.values)
          if (draft.genres.contains(genre)) genre.code,
      ],
      genreCustomName: draft.genreCustomName,
      recruitTeamCount: draft.recruitTeamCount,
      performDate: _isoDate(draft.performDate!),
      startTime: draft.startTime,
      endTime: draft.endTime,
      place: draft.venue?.name.trim(),
      address: address == null || address.isEmpty ? null : address,
      region: draft.venue?.region,
      latitude: coordinates?.latitude,
      longitude: coordinates?.longitude,
      rentalFee: draft.rentalFee,
      posterImageUrl: posterImageUrl,
    );
    final cancellation = Completer<void>();
    _inFlight[band.id] = cancellation;
    unawaited(
      abandoned?.then((_) {
        if (!cancellation.isCompleted) cancellation.complete();
      }),
    );
    try {
      // 폼 입력 중 대표자가 바뀌었으면 POST를 보내지 않는다.
      try {
        await _hostBands!.fetchHostBands();
      } catch (error) {
        throw ConcertCreationFailure(
          error is NetworkException
              ? ConcertCreationFailureReason.network
              : ConcertCreationFailureReason.rejected,
          error,
        );
      }
      if (cancellation.isCompleted || !_hostBands.confirms(band)) {
        throw const ConcertCreationFailure(
          ConcertCreationFailureReason.forbidden,
        );
      }
      final result = await _service!.create(
        request,
        abandoned: cancellation.future,
      );
      if (!identical(_inFlight[band.id], cancellation)) {
        throw const ConcertCreationFailure(
          ConcertCreationFailureReason.forbidden,
        );
      }
      return result.concertId;
    } on ConcertCreationFailure {
      rethrow;
    } catch (error) {
      // 네트워크 오류와 성공 응답 해석 오류를 이 외부 경계에서 같은 실패 모델로 바꾼다.
      final reason = error is AppException
          ? _reasonOf(error)
          : ConcertCreationFailureReason.uncertain;
      if (identical(_inFlight[band.id], cancellation) &&
          reason == ConcertCreationFailureReason.uncertain) {
        _unconfirmedBands.add(band.id);
      }
      throw ConcertCreationFailure(reason, error);
    } finally {
      if (identical(_inFlight[band.id], cancellation)) {
        _inFlight.remove(band.id);
      }
    }
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// 서버 오류 → 실패 이유 (docs/api/concert-create.md "에러").
  static ConcertCreationFailureReason _reasonOf(
    AppException error,
  ) => switch (error) {
    NetworkException() => ConcertCreationFailureReason.network,
    ApiException(statusCode: final status)
        when status == null || status < 400 || status >= 500 =>
      ConcertCreationFailureReason.uncertain,
    ApiException(code: 'CONCERT_002') => ConcertCreationFailureReason.pastDate,
    ApiException(code: 'COMMON_004' || 'COMMON_001' || 'CONCERT_010') =>
      ConcertCreationFailureReason.invalidInput,
    ApiException(code: 'AUTH_005') => ConcertCreationFailureReason.forbidden,
    ApiException() => ConcertCreationFailureReason.rejected,
    UnknownApiException() => ConcertCreationFailureReason.uncertain,
  };
}
