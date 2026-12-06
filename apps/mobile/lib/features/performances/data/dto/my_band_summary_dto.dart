import 'package:json_annotation/json_annotation.dart';

part 'my_band_summary_dto.g.dart';

/// 공연·문의에서 쓰는 내 밴드 목록의 필드만 읽는다. 가입 코드는 보관하지 않는다.
@JsonSerializable(createToJson: false)
class MyBandSummaryDto {
  const MyBandSummaryDto({
    required this.bandId,
    required this.name,
    required this.role,
  });

  factory MyBandSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$MyBandSummaryDtoFromJson(json);

  @JsonKey(fromJson: _positiveId)
  final int bandId;
  @JsonKey(fromJson: _name)
  final String name;
  final MyBandRole role;

  static int _positiveId(Object? id) => switch (id) {
    final int id when id > 0 => id,
    _ => throw const FormatException('밴드 ID가 양의 정수가 아닙니다.'),
  };
  static String _name(Object? value) => switch (value) {
    final String name when name.trim().isNotEmpty => name,
    _ => throw const FormatException('밴드 이름이 올바르지 않습니다.'),
  };
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum MyBandRole { leader, member }
