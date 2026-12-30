import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/dto/schedule_dto.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';

void main() {
  const selected = SchedulePlace(
    name: '합주실',
    address: '서울 마포구',
    latitude: 37.551234567,
    longitude: 126.921234567,
  );

  test('선택한 장소는 단일 문자열로 저장하고 응답에서 같은 핀과 주소를 복구한다', () {
    final draft = ScheduleDraft(
      title: '일정',
      type: ScheduleType.practice,
      date: DateTime(2026, 12, 20),
      visibility: ScheduleVisibility.all,
      place: selected.name,
      selectedPlace: selected,
    );
    final body = ScheduleWriteRequestDto.of(draft).toJson();
    expect(body['place'], '합주실\n서울 마포구\n위치: (37.551234567, 126.921234567)');
    expect(body.keys, isNot(contains('latitude')));
    final response = ScheduleResponseDto(
      scheduleId: 1,
      title: draft.title,
      kind: 'PRACTICE',
      date: '2026-12-20',
      visibility: 'ALL',
      place: body['place'] as String,
    ).toModel(5);
    expect(response.selectedPlace?.coordinates, selected.coordinates);
    expect(response.selectedPlace?.address, selected.address);
    expect(ScheduleDraft.of(response).place, selected.name);
    expect(ScheduleDraft.of(response).storedPlace, body['place']);
  });

  test('저장 후 합친 장소 전체가 200자를 넘으면 제출할 수 없다', () {
    final draft = ScheduleDraft(
      title: '일정',
      type: ScheduleType.practice,
      date: DateTime(2026, 12, 20),
      startTime: const ScheduleTime(14, 0),
      endTime: const ScheduleTime(17, 0),
      visibility: ScheduleVisibility.all,
      selectedPlace: SchedulePlace(
        name: '가' * 100,
        address: '나' * 100,
        latitude: 37.55,
        longitude: 126.92,
      ),
    );
    expect(draft.canSubmit, isFalse);
    expect(draft.storedPlace.length, greaterThan(200));
    expect(
      draft.copyWith(place: '가' * 200, selectedPlace: () => null).canSubmit,
      isTrue,
    );
    expect(
      draft.copyWith(place: '가' * 201, selectedPlace: () => null).canSubmit,
      isFalse,
    );
  });

  test('일반 좌표 문장과 깨진 서명은 새 장소로 해석하지 않는다', () {
    for (final text in [
      '기존 장소',
      '(37.55, 126.92)',
      '합주실\n서울 마포구\n(37.55, 126.92)',
      '합주실\n서울 마포구\n위치: (NaN, 126.92)',
      '합주실\n서울 마포구\n위치: (0.0, 126.92)',
      '합주실\n서울 마포구\n위치: (91.0, 126.92)',
      '합주실\n서울 마포구\n위치: (37.55, 181.0)',
      '합주실\n서울 마포구\n위치: (37.55, 126.92)\n다른 줄',
    ]) {
      expect(SchedulePlace.fromStoredText(text), isNull, reason: text);
    }
    final manual = ScheduleDraft(place: '37.55, 126.92');
    expect(manual.selectedPlace, isNull);
    expect(manual.storedPlace, '37.55, 126.92');
  });

  test('작은 소수와 음수 좌표도 반올림 없이 가독 형식으로 왕복한다', () {
    const place = SchedulePlace(
      name: '장소',
      address: '주소',
      latitude: -37.55,
      longitude: 0.0000001,
    );
    expect(place.toStoredText(), '장소\n주소\n위치: (-37.55, 0.0000001)');
    expect(
      SchedulePlace.fromStoredText(place.toStoredText())?.coordinates,
      place.coordinates,
    );
  });

  test('선택한 장소는 이름과 주소, 유효한 좌표 한 쌍을 보존한다', () {
    const place = SchedulePlace(
      name: '합주실',
      address: '서울 마포구',
      latitude: 37.55,
      longitude: 126.92,
    );
    expect(place.name, '합주실');
    expect(place.address, '서울 마포구');
    expect(place.coordinates, (latitude: 37.55, longitude: 126.92));
  });

  test('깨진 좌표는 지도나 외부 링크 대상으로 쓰지 않는다', () {
    for (final latitude in [double.nan, double.infinity, 91.0]) {
      expect(
        SchedulePlace(
          name: '합주실',
          address: '',
          latitude: latitude,
          longitude: 126.92,
        ).coordinates,
        isNull,
      );
    }
    expect(
      const SchedulePlace(
        name: '합주실',
        address: '',
        latitude: 37,
        longitude: -181,
      ).coordinates,
      isNull,
    );
  });
}
