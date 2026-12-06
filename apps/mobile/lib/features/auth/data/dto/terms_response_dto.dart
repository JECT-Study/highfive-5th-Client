import 'package:json_annotation/json_annotation.dart';

import '../../models/term.dart';

part 'terms_response_dto.g.dart';

/// `GET /api/v1/terms` 응답의 `data` (docs/api/terms.md).
@JsonSerializable(createToJson: false)
class TermsResponseDto {
  const TermsResponseDto({required this.terms});

  factory TermsResponseDto.fromJson(Map<String, dynamic> json) =>
      _$TermsResponseDtoFromJson(json);

  /// 필수 → 선택 순서.
  final List<TermDto> terms;

  List<Term> toModel() => [for (final term in terms) term.toModel()];
}

@JsonSerializable(createToJson: false)
class TermDto {
  const TermDto({
    required this.id,
    required this.code,
    required this.title,
    required this.version,
    required this.required,
    required this.contentUrl,
  });

  factory TermDto.fromJson(Map<String, dynamic> json) =>
      _$TermDtoFromJson(json);

  final int id;

  /// 약관 종류 코드. 설정 화면이 이용약관·개인정보 처리방침을 찾는 데 쓴다.
  final String code;
  final String title;

  /// 약관 버전. 앱은 아직 쓰지 않는다 (동의 저장은 `id`로 한다).
  final String version;
  final bool required;

  /// 본문 페이지 주소. 없거나(null) 비어 있으면 앱은 "보기"를 숨긴다.
  /// 서버는 본문이 아직 없으면 null을 보낸다 (Swagger `TermItem`).
  final String? contentUrl;

  Term toModel() => Term(
    id: id,
    code: code,
    title: title,
    required: required,
    contentUrl: switch (contentUrl) {
      final url? when url.isNotEmpty => url,
      _ => null,
    },
  );
}
