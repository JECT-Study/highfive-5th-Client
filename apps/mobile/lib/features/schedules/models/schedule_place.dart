/// 검색에서 선택한 장소. 서버 저장 형식과 지도 SDK에 의존하지 않는다.
class SchedulePlace {
  const SchedulePlace({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;

  static const maxStoredLength = 200;

  ({double latitude, double longitude})? get coordinates =>
      latitude.isFinite &&
          latitude != 0 &&
          latitude.abs() <= 90 &&
          longitude.isFinite &&
          longitude != 0 &&
          longitude.abs() <= 180
      ? (latitude: latitude, longitude: longitude)
      : null;

  /// API의 단일 place 필드에만 넣는 임시 가독 형식. 좌표 정밀도는 바꾸지 않는다.
  String toStoredText() =>
      '${name.trim()}\n${address.trim()}\n위치: (${_decimal(latitude)}, ${_decimal(longitude)})';

  bool get canStore =>
      coordinates != null &&
      name.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      !name.trim().contains(RegExp(r'[\r\n]')) &&
      !address.trim().contains(RegExp(r'[\r\n]')) &&
      toStoredText().length <= maxStoredLength;

  /// 서버 응답 경계에서만 해석한다. 직접 입력 중인 텍스트에는 적용하지 않는다.
  static SchedulePlace? fromStoredText(String? text) {
    if (text == null || text.length > maxStoredLength) return null;
    final lines = text.split('\n');
    if (lines.length != 3) return null;
    final match = RegExp(r'^위치: \((-?\d+\.\d+), (-?\d+\.\d+)\)$')
        .firstMatch(lines.last);
    if (match == null) return null;
    final latitude = double.tryParse(match[1]!);
    final longitude = double.tryParse(match[2]!);
    if (latitude == null || longitude == null) return null;
    final place = SchedulePlace(
      name: lines[0],
      address: lines[1],
      latitude: latitude,
      longitude: longitude,
    );
    return place.canStore && place.toStoredText() == text ? place : null;
  }

  static String _decimal(double value) {
    final text = value.toString();
    final parts = text.split('e');
    if (parts.length == 1) return text;
    final negative = parts.first.startsWith('-');
    final mantissa = parts.first.replaceFirst('-', '');
    final digits = mantissa.replaceFirst('.', '');
    final point = mantissa.split('.').first.length + int.parse(parts.last);
    final decimal = point <= 0
        ? '0.${'0' * -point}$digits'
        : point >= digits.length
        ? '$digits${'0' * (point - digits.length)}.0'
        : '${digits.substring(0, point)}.${digits.substring(point)}';
    return negative ? '-$decimal' : decimal;
  }
}
