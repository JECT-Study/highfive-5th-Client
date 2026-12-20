import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import { findCssViolations, isChecked } from './check-tokens.mjs';

function rules(source) {
  return findCssViolations('a.module.css', source).map((violation) => violation.rule);
}

test('색 리터럴은 hex와 rgb 함수 모두 위반이다', () => {
  assert.deepEqual(rules('.a { color: #fff; }'), ['color-literal']);
  assert.deepEqual(rules('.a { background: rgb(0 0 0 / 0.5); }'), ['color-literal']);
});

test('선택자의 #root는 위반이 아니다', () => {
  assert.deepEqual(rules('#root { display: block; }'), []);
  assert.deepEqual(rules('#root {}'), []);
});

test('간격은 토큰이나 0만 허용하고 px 직접 값은 위반이다', () => {
  assert.deepEqual(rules('.a { padding: 12px; }'), ['raw-length']);
  assert.deepEqual(rules('.a { padding: var(--space-3); }'), []);
  assert.deepEqual(rules('.a { gap: 0; }'), []);
});

test('토큰과 직접 값을 섞은 calc는 위반이다', () => {
  assert.deepEqual(rules('.a { padding: calc(var(--space-4) + 2px); }'), ['raw-length']);
});

test('함수가 든 var() 폴백은 통째로 제거해 위반이 아니다', () => {
  assert.deepEqual(rules('.a { gap: var(--space, calc(1px + 2px)); }'), []);
  assert.deepEqual(rules('.a { gap: var(--space, min(4px, 1vw)); }'), []);
});

test('var() 바깥의 직접 길이는 폴백이 있어도 위반이다', () => {
  assert.deepEqual(rules('.a { padding: var(--a, 8px) 12px; }'), ['raw-length']);
});

test('닫히지 않은 var(도 예외 없이 끝난다', () => {
  assert.doesNotThrow(() => rules('.a { gap: var(--space, calc(1px; }'));
});

test('같은 줄 주석이나 주석만 있는 윗줄은 직접 길이를 허용한다', () => {
  assert.deepEqual(rules('.a { padding: 12px; /* 사유 */ }'), []);
  assert.deepEqual(rules('.a {\n  /* 사유 */\n  padding: 12px;\n}'), []);
});

test('주석이 있어도 색 리터럴은 여전히 위반이다', () => {
  assert.deepEqual(rules('.a { color: #fff; /* 사유 */ }'), ['color-literal']);
});

test('주석 안의 값은 검사하지 않고 위반 줄 번호를 돌려준다', () => {
  assert.deepEqual(rules('/* color: #fff; padding: 12px; */\n.a { margin: 0; }'), []);
  const [violation] = findCssViolations('b.css', '.a {\n  display: flex;\n  gap: 8px;\n}');
  assert.equal(violation.path, 'b.css');
  assert.equal(violation.line, 3);
});

test('width와 컴포넌트 토큰은 검사하지 않는다', () => {
  assert.deepEqual(rules('.a { width: 480px; max-width: 480px; border: 1px solid var(--c); }'), []);
});

test('여러 줄에 걸친 선언도 값을 검사한다', () => {
  assert.deepEqual(rules('.a {\n  padding: var(--space-1)\n    6px;\n}'), ['raw-length']);
});

test('url() 안의 조각(#abcdef)은 색 리터럴이 아니다', () => {
  assert.deepEqual(rules('.a { mask: url("a.svg#abcdef"); }'), []);
  assert.deepEqual(rules('.a { background: url(a.svg#abc) #fff; }'), ['color-literal']);
});

test('길이 속성별로 직접 값은 위반이고 단위 없는 값은 허용한다', () => {
  assert.deepEqual(rules('.a { font-size: 14px; }'), ['raw-length']);
  assert.deepEqual(rules('.a { letter-spacing: 0.5px; }'), ['raw-length']);
  assert.deepEqual(rules('.a { border-top-left-radius: 4px; }'), ['raw-length']);
  assert.deepEqual(rules('.a { padding: 1rem; }'), ['raw-length']);
  assert.deepEqual(rules('.a { margin: 0.5em; }'), ['raw-length']);
  assert.deepEqual(rules('.a { line-height: 1.4; }'), []);
  assert.deepEqual(rules('.a { line-height: 20px; }'), ['raw-length']);
});

test('미디어 쿼리 조건은 건너뛰고 안쪽 선언만 줄 번호와 함께 위반이다', () => {
  const source = '@media (min-width: 600px) {\n  .a { padding: 12px; }\n}';
  const violations = findCssViolations('a.css', source);
  assert.deepEqual(
    violations.map(({ rule, line }) => ({ rule, line })),
    [{ rule: 'raw-length', line: 2 }],
  );
});

test('주석은 바로 아랫줄 선언만 면제한다', () => {
  const source = '.a {\n  /* reason */\n  padding: 12px;\n  margin: 12px;\n}';
  const violations = findCssViolations('a.css', source);
  assert.equal(violations.length, 1);
  assert.equal(violations[0].rule, 'raw-length');
  assert.equal(violations[0].line, 4);
});

test('심볼릭 링크로 실행해도 검사를 수행한다', () => {
  const dir = mkdtempSync(join(tmpdir(), 'check-tokens-'));
  try {
    const link = join(dir, 'link.mjs');
    symlinkSync(fileURLToPath(new URL('./check-tokens.mjs', import.meta.url)), link);
    const result = spawnSync(process.execPath, [link], { encoding: 'utf8' });
    assert.equal(result.status, 0);
    assert.match(result.stdout, /^디자인 토큰 OK \(\d+ files\)/);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('isChecked는 토큰 정의 파일만 제외한다', () => {
  assert.equal(isChecked('src/shared/styles/tokens.css'), false);
  assert.equal(isChecked('src/shared/styles/colors.generated.css'), false);
  assert.equal(isChecked('src/shared/styles/global.css'), true);
  assert.equal(isChecked('src/features/bands/pages/BandInvitePage.module.css'), true);
});
