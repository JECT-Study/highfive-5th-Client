import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_tokens.dart' as checker;

const _view = 'features/auth/presentation/views/v.dart';

void main() {
  // 공개 검사 계약: 규칙을 빠뜨리거나 생성·호출 중 한 모양만 보면 실패한다.
  const constructors = <(String, String)>[
    ('Color(0xFF000000)', 'color-literal'),
    ('Color.fromARGB(255, 0, 0, 0)', 'color-literal'),
    ('Color.fromRGBO(0, 0, 0, 1)', 'color-literal'),
    ('Color.from(alpha: 1, red: 0, green: 0, blue: 0)', 'color-literal'),
    ('ui.Color(0xFF000000)', 'color-literal'),
    ('ui.Color.fromARGB(255, 0, 0, 0)', 'color-literal'),
    ('ui.Color.fromRGBO(0, 0, 0, 1)', 'color-literal'),
    ('ui.Color.from(alpha: 1, red: 0, green: 0, blue: 0)', 'color-literal'),
    ('EdgeInsets.all(16)', 'raw-spacing'),
    ('EdgeInsets.only(left: 16)', 'raw-spacing'),
    ('EdgeInsets.symmetric(horizontal: 16)', 'raw-spacing'),
    ('m.EdgeInsets.all(16)', 'raw-spacing'),
    ('m.EdgeInsets.only(left: 16)', 'raw-spacing'),
    ('m.EdgeInsets.symmetric(horizontal: 16)', 'raw-spacing'),
    ('EdgeInsetsDirectional.only(start: 16)', 'raw-spacing'),
    ('EdgeInsetsDirectional.fromSTEB(1, 0, 0, 0)', 'raw-spacing'),
    ('m.EdgeInsetsDirectional.only(start: 16)', 'raw-spacing'),
    ('m.EdgeInsetsDirectional.fromSTEB(1, 0, 0, 0)', 'raw-spacing'),
    ('BorderRadius.circular(8)', 'raw-radius'),
    ('m.BorderRadius.circular(8)', 'raw-radius'),
    ('BorderRadiusDirectional.circular(8)', 'raw-radius'),
    ('m.BorderRadiusDirectional.circular(8)', 'raw-radius'),
    ('Radius.circular(8)', 'raw-radius'),
    ('Radius.elliptical(0, 8)', 'raw-radius'),
    ('m.Radius.circular(8)', 'raw-radius'),
    ('m.Radius.elliptical(0, 8)', 'raw-radius'),
    ('TextStyle(fontSize: 0)', 'raw-font-size'),
    ('SizedBox(height: 8)', 'raw-gap'),
    ('SizedBox(width: 8)', 'raw-gap'),
    ('m.SizedBox(height: 8)', 'raw-gap'),
  ];
  for (final (call, rule) in constructors) {
    for (final keyword in ['', 'const ', 'new ']) {
      test('$keyword$call 검출', () {
        final found = checker.findTokenViolations(
          _view,
          "import 'dart:ui' as ui;\n"
          "import 'package:flutter/material.dart' as m;\n"
          'final x = $keyword$call;',
        );

        expect(found.map((v) => v.rule), [rule]);
      });
    }
  }

  const cases = <(String, String, String, List<String>)>[
    ('팔레트 참조', _view, 'final x = Colors.red;', ['material-colors']),
    (
      '접두어 팔레트 참조',
      _view,
      "import 'package:flutter/material.dart' as material;\n"
          'final x = material.Colors.red;',
      ['material-colors'],
    ),
    (
      '접두어 투명색',
      _view,
      "import 'package:flutter/material.dart' as material;\n"
          'final x = material.Colors.transparent;',
      [],
    ),
    ('소문자 메서드', _view, 'final x = something.color(0xFF000000);', []),
    ('컨텍스트 색 속성', _view, 'final x = context.colors.x;', []),
    ('간격 보간', _view, 'final x = EdgeInsets.lerp(a, b, 0.5);', []),
    ('방향 간격 보간', _view, 'final x = EdgeInsetsDirectional.lerp(a, b, 0.5);', []),
    ('접두어 간격 보간', _view, 'final x = m.EdgeInsets.lerp(a, b, 0.5);', []),
    (
      '접두어 방향 간격 보간',
      _view,
      'final x = m.EdgeInsetsDirectional.lerp(a, b, 0.5);',
      [],
    ),
    (
      '네 방향 간격 생성자',
      _view,
      'final x = EdgeInsets.fromLTRB(1, 2, 3, 4);',
      ['raw-spacing', 'raw-spacing', 'raw-spacing', 'raw-spacing'],
    ),
    (
      '접두어 네 방향 간격 생성자',
      _view,
      'final x = m.EdgeInsets.fromLTRB(1, 2, 3, 4);',
      ['raw-spacing', 'raw-spacing', 'raw-spacing', 'raw-spacing'],
    ),
    (
      '방향 모서리 토큰',
      _view,
      'final x = BorderRadiusDirectional.circular(AppRadius.x4);',
      [],
    ),
    (
      '접두어 방향 모서리 토큰',
      _view,
      'final x = m.BorderRadiusDirectional.circular(AppRadius.x4);',
      [],
    ),
    (
      '팔레트 단계 참조',
      _view,
      'final x = Colors.grey.shade100;',
      ['material-colors'],
    ),
    (
      '색에는 줄 끝 예외가 없다',
      _view,
      'final x = Color(0xFF000000); // 이유',
      ['color-literal'],
    ),
    (
      '팔레트에는 윗줄 예외가 없다',
      _view,
      '// 이유\nfinal x = Colors.white;',
      ['material-colors'],
    ),
    (
      '기능 색 테마',
      _view,
      'final x = Theme.of(context).colorScheme.primary;',
      ['material-theme'],
    ),
    (
      'app 글자 테마',
      'app/app.dart',
      'final x = Theme.of(context).textTheme;',
      ['material-theme'],
    ),
    (
      '공용 테마 접근',
      'shared/widgets/w.dart',
      'final x = Theme.of(context).colorScheme;',
      [],
    ),
    ('다른 테마 속성', _view, 'final x = Theme.of(context).platform;', []),
    ('다른 객체 속성', _view, 'final x = other.colorScheme;', []),
    ('투명색', _view, 'final x = Colors.transparent;', []),
    ('간격 토큰', _view, 'final x = EdgeInsets.all(AppSpacing.x4);', []),
    ('간격 zero', _view, 'final x = EdgeInsets.zero;', []),
    ('간격 0', _view, 'final x = const EdgeInsets.all((-0.0));', []),
    ('반지름 0', _view, 'final x = Radius.circular(0);', []),
    ('간격 합성', _view, 'final x = EdgeInsets.all(AppSpacing.x4 + 2);', []),
    ('고정 크기', _view, 'final x = Container(width: 8, height: 16);', []),
    ('아이콘 크기', _view, 'final x = Icon(icon, size: 18);', []),
    ('자식 있는 박스', _view, 'final x = SizedBox(height: 8, child: x);', []),
    ('정사각형 박스', _view, 'final x = SizedBox.square(dimension: 8);', []),
    ('박스 0', _view, 'final x = const SizedBox(width: 0, height: -0.0);', []),
    ('주석 속 호출', _view, '// Color(0xFF000000)\n/* Colors.red */', []),
    ('문자열 속 호출', _view, "final x = 'Color(0xFF000000)';", []),
    (
      '문자열의 주석 표시는 예외가 아니다',
      _view,
      "final x = Text('// 이유', fontSize: 12);",
      ['raw-font-size'],
    ),
    (
      '이전 코드의 주석은 예외가 아니다',
      _view,
      'final a = 0; // 이유\nfinal x = EdgeInsets.all(16);',
      ['raw-spacing'],
    ),
    (
      '떨어진 주석은 예외가 아니다',
      _view,
      '// 이유\n\nfinal x = EdgeInsets.all(16);',
      ['raw-spacing'],
    ),
    (
      '다른 줄의 주석은 예외가 아니다',
      _view,
      'final x = EdgeInsets.only(\nleft: 16,\n); // 이유',
      ['raw-spacing'],
    ),
    (
      '한 호출의 위반 인자를 각각 보고',
      _view,
      'final x = EdgeInsets.symmetric(horizontal: 16, vertical: 8);',
      ['raw-spacing', 'raw-spacing'],
    ),
    (
      '여러 줄 괄호 안 리터럴의 사유',
      _view,
      'final x = EdgeInsets.all((\n16 // 시안 치수\n));',
      [],
    ),
    (
      '여러 줄 괄호 밖 주석은 사유가 아니다',
      _view,
      'final x = EdgeInsets.all(( // 시안 치수\n16\n));',
      ['raw-spacing'],
    ),
  ];
  for (final (name, from, source, rules) in cases) {
    test(name, () {
      final found = checker.findTokenViolations(from, source);

      expect(found.map((v) => v.rule), rules);
    });
  }

  for (final (call, rule) in [
    ('EdgeInsets.all((-16))', 'raw-spacing'),
    ('Radius.circular((-8.0))', 'raw-radius'),
    ('custom(fontSize: (-12))', 'raw-font-size'),
    ('SizedBox(height: (-8))', 'raw-gap'),
  ]) {
    test('$rule 음수와 괄호', () {
      expect(
        checker
            .findTokenViolations(_view, 'final x = $call;')
            .map((v) => v.rule),
        [rule],
      );
    });
    for (final source in [
      'final x = $call; // 시안 치수',
      '// 시안 치수\nfinal x = $call;',
    ]) {
      test('$rule 사유 주석: $source', () {
        expect(checker.findTokenViolations(_view, source), isEmpty);
      });
    }
    test('$rule 블록 주석은 사유가 아니다', () {
      expect(
        checker
            .findTokenViolations(_view, '/* 시안 치수 */\nfinal x = $call;')
            .map((v) => v.rule),
        [rule],
      );
    });
  }

  test('여러 줄 호출은 실제 위반 위치를 보고한다', () {
    const source = '''
final a = Color(
  0xFF000000,
);
final b = EdgeInsets.only(
  left: 16,
);
''';

    final found = checker.findTokenViolations(_view, source);

    expect(found.map((v) => (v.line, v.rule)), [
      (1, 'color-literal'),
      (5, 'raw-spacing'),
    ]);
  });

  for (final (path, checked) in [
    ('shared/theme/app_colors.dart', false),
    ('features/a/model.g.dart', false),
    ('features/a/model.freezed.dart', false),
    ('features/a/model.generated.dart', false),
    ('shared/widgets/w.dart', true),
    ('features/auth/presentation/views/v.dart', true),
    ('app/app.dart', true),
    ('shared/theme_preview.dart', true),
  ]) {
    test('검사 대상 $path = $checked', () {
      expect(checker.isChecked(path), checked);
    });
  }
}
