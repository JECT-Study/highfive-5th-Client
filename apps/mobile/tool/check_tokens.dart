// lib/의 직접 색·간격·모서리·글자 크기를 검사한다 (docs/design-tokens.md 5절).
// 실행: fvm dart run tool/check_tokens.dart (위반 1, lib/ 없음 2)
// 검사하지 않음: width/height/size 고정 크기, 토큰끼리의 연산,
// 화면 코드의 컴포넌트 토큰. 선언을 거친 상수의 값은 해석하지 않는다.
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/ast/token.dart';

void main() {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    stderr.writeln('lib/ 폴더가 없다. apps/mobile 에서 실행한다.');
    exit(2);
  }
  final files =
      libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.dart') && isChecked(_libRelative(f.path)),
          )
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final violations = <String>[];
  for (final file in files) {
    final from = _libRelative(file.path);
    for (final v in findTokenViolations(from, file.readAsStringSync())) {
      violations.add('${file.path}:${v.line}  [${v.rule}] ${v.reason}');
    }
  }
  if (violations.isEmpty) {
    stdout.writeln('디자인 토큰 OK (${files.length} files)');
    return;
  }
  stderr.writeln('디자인 토큰 위반 ${violations.length}건 (docs/design-tokens.md 5절)');
  violations.forEach(stderr.writeln);
  exit(1);
}

String _libRelative(String path) =>
    path.replaceAll(r'\', '/').substring('lib/'.length);

bool isChecked(String libRelativePath) =>
    !libRelativePath.startsWith('shared/theme/') &&
    ![
      '.g.dart',
      '.freezed.dart',
      '.generated.dart',
    ].any(libRelativePath.endsWith);

class TokenViolation {
  const TokenViolation(this.line, this.rule, this.reason);

  final int line;
  final String rule;
  final String reason;
}

/// [from]은 lib 기준 경로다. 해석 없는 AST로 직접 쓴 값만 검사한다.
List<TokenViolation> findTokenViolations(String from, String source) {
  if (!isChecked(from)) return [];
  final unit = parseString(content: source, throwIfDiagnostics: false).unit;
  final visitor = _TokenVisitor(from, source, unit);
  unit.accept(visitor);
  return visitor.found;
}

class _TokenVisitor extends RecursiveAstVisitor<void> {
  _TokenVisitor(this.from, String source, this.unit) {
    // 파서가 분리한 실제 주석만 읽어 문자열 속 //가 예외가 되지 않게 한다.
    final lines = source.split('\n');
    Token? token = unit.beginToken;
    while (token != null) {
      for (
        Token? comment = token.precedingComments;
        comment != null;
        comment = comment.next
      ) {
        final start = unit.lineInfo.getLocation(comment.offset);
        final end = unit.lineInfo.getLocation(comment.end);
        if (comment.lexeme.startsWith('//')) {
          trailingComments[start.lineNumber] = comment.offset;
        }
        if (start.lineNumber == end.lineNumber &&
            lines[start.lineNumber - 1]
                .substring(0, start.columnNumber - 1)
                .trim()
                .isEmpty &&
            lines[end.lineNumber - 1]
                .substring(end.columnNumber - 1)
                .trim()
                .isEmpty) {
          commentOnlyLines.add(start.lineNumber);
        }
      }
      if (token.isEof) break;
      token = token.next;
    }
  }

  final String from;
  final CompilationUnit unit;
  final found = <TokenViolation>[];
  final trailingComments = <int, int>{};
  final commentOnlyLines = <int>{};

  void _report(AstNode node, String rule, String reason) {
    found.add(
      TokenViolation(
        unit.lineInfo.getLocation(node.offset).lineNumber,
        rule,
        reason,
      ),
    );
  }

  void _dimension(Expression expression, String rule, {bool allowZero = true}) {
    final number = _number(expression);
    if (number == null) return;
    final (value, literal) = number;
    if (allowZero && value == 0) return;
    final line = unit.lineInfo.getLocation(literal.offset).lineNumber;
    final commentOffset = trailingComments[line];
    if ((commentOffset != null && commentOffset >= literal.end) ||
        commentOnlyLines.contains(line - 1)) {
      return;
    }
    _report(literal, rule, '직접 쓴 치수 대신 디자인 토큰을 사용한다');
  }

  void _constructor(
    (String, String) constructor,
    ArgumentList arguments,
    AstNode node,
  ) {
    final (type, name) = constructor;
    if (type == 'Color' &&
        const {'', 'fromARGB', 'fromRGBO', 'from'}.contains(name)) {
      _report(node, 'color-literal', '직접 만든 색 대신 의미 색 토큰을 사용한다');
    }
    final rule = switch (constructor) {
      ('EdgeInsets' || 'EdgeInsetsDirectional', _) => 'raw-spacing',
      ('BorderRadius', 'circular') ||
      ('Radius', 'circular' || 'elliptical') => 'raw-radius',
      ('SizedBox', '')
          when !arguments.arguments.whereType<NamedArgument>().any(
            (a) => a.name.lexeme == 'child',
          ) =>
        'raw-gap',
      _ => null,
    };
    if (rule == null) return;
    for (final argument in arguments.arguments) {
      if (rule == 'raw-gap' &&
          (argument is! NamedArgument ||
              !const {'width', 'height'}.contains(argument.name.lexeme))) {
        continue;
      }
      _dimension(argument.argumentExpression, rule);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    final constructor = switch (target) {
      null => (node.methodName.name, ''),
      SimpleIdentifier() => (target.name, node.methodName.name),
      _ => null,
    };
    if (constructor != null) {
      _constructor(constructor, node.argumentList, node);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName;
    // 해석 전에는 Color.fromARGB가 import 접두어 + 타입으로도 표현된다.
    // 검사하는 타입은 제네릭이 없으므로 양 끝 이름 토큰으로 구분한다.
    final type = constructor.beginToken.lexeme;
    final name = constructor.endToken.lexeme;
    _constructor((type, name == type ? '' : name), node.argumentList, node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == 'fontSize') {
      _dimension(node.argumentExpression, 'raw-font-size', allowZero: false);
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _materialColor(node.prefix.name, node.identifier.name, node);
    super.visitPrefixedIdentifier(node);
  }

  void _materialColor(String target, String name, AstNode node) {
    if (target == 'Colors' && name != 'transparent') {
      _report(node, 'material-colors', 'Colors.transparent 외에는 의미 색 토큰을 사용한다');
    }
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    final target = node.target;
    final name = node.propertyName.name;
    if (target is SimpleIdentifier) {
      _materialColor(target.name, name, node);
    }
    if ((from.startsWith('features/') || from.startsWith('app/')) &&
        const {'colorScheme', 'textTheme'}.contains(name)) {
      if (target case MethodInvocation(
        target: SimpleIdentifier(name: 'Theme'),
        methodName: SimpleIdentifier(name: 'of'),
      )) {
        _report(
          node,
          'material-theme',
          '화면에서는 context.colors·context.textStyles를 사용한다',
        );
      }
    }
    super.visitPropertyAccess(node);
  }
}

(num, Expression)? _number(Expression expression) => switch (expression) {
  IntegerLiteral(value: final num value) => (value, expression),
  DoubleLiteral() => (expression.value, expression),
  ParenthesizedExpression() => _number(expression.expression),
  PrefixExpression(operator: final operator, operand: final operand)
      when operator.lexeme == '-' =>
    switch (_number(operand)) {
      (final value, final literal) => (-value, literal),
      null => null,
    },
  _ => null,
};
