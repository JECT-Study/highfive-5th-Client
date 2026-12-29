import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';

void main() {
  test('시각 글자: 분이 없으면 시만, 있으면 분까지 붙인다', () {
    expect(const ScheduleTime(18, 0).hourLabel, '18시');
    expect(const ScheduleTime(9, 30).hourLabel, '9시 30분');
    expect(const ScheduleTime(9, 5).label, '09:05');
  });
}
