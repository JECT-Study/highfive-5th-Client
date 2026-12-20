import { readdirSync, readFileSync, realpathSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const webRoot = join(import.meta.dirname, '..');
const excluded = new Set([
  'src/shared/styles/tokens.css',
  'src/shared/styles/colors.generated.css',
]);

const colorLiteral = /#[0-9a-f]{3,8}\b|\b(?:rgba?|hsla?)\(/i;
const lengthProperty = new RegExp(
  `^(?:${[
    '(?:padding|margin)(?:-(?:top|right|bottom|left|block|inline)(?:-(?:start|end))?)?',
    'inset(?:-(?:top|right|bottom|left|block|inline)(?:-(?:start|end))?)?',
    '(?:row-|column-)?gap',
    'border(?:-(?:top|bottom|start|end)-(?:left|right|start|end))?-radius',
    'font-size|letter-spacing|line-height',
  ].join('|')})$`,
);
const rawLength = /(?<![\w.])-?(\d*\.?\d+)(?:px|rem|em)\b/g;
const urlCall = /url\(\s*(?:"[^"]*"|'[^']*'|[^)]*)\s*\)/gi;

export function isChecked(path) {
  return path.endsWith('.css') && !excluded.has(path);
}

function withoutVars(value) {
  let result = '';
  let i = 0;
  while (i < value.length) {
    if (!value.startsWith('var(', i)) {
      result += value[i];
      i += 1;
      continue;
    }
    let depth = 0;
    let end = i + 3;
    for (; end < value.length; end += 1) {
      if (value[end] === '(') depth += 1;
      if (value[end] === ')') depth -= 1;
      if (depth === 0) break;
    }
    i = end + 1;
  }
  return result;
}

function hasRawLength(value) {
  return [...withoutVars(value).matchAll(rawLength)].some((match) => Number(match[1]) !== 0);
}

/** 주석을 공백으로 바꾼 코드와, 주석이 걸친 줄 번호(1부터)를 돌려준다. */
function maskComments(source) {
  const commentLines = new Set();
  let code = '';
  let line = 1;
  for (let i = 0; i < source.length; i += 1) {
    if (source.startsWith('/*', i)) {
      const end = source.indexOf('*/', i + 2);
      const stop = end === -1 ? source.length : end + 2;
      for (const char of source.slice(i, stop)) {
        commentLines.add(line);
        if (char === '\n') {
          line += 1;
          code += '\n';
        } else {
          code += ' ';
        }
      }
      commentLines.add(line);
      i = stop - 1;
    } else {
      if (source[i] === '\n') line += 1;
      code += source[i];
    }
  }
  return { code, commentLines };
}

/** 선언(`속성: 값`)만 골라 시작·끝 줄과 함께 돌려준다. 선택자와 at-rule은 제외한다. */
function declarations(code) {
  const found = [];
  let text = '';
  let startLine = 0;
  let line = 1;
  let quote = '';
  const flush = () => {
    const statement = text.trim();
    const colon = statement.indexOf(':');
    if (colon > 0 && !statement.startsWith('@')) {
      const property = statement.slice(0, colon).trim().toLowerCase();
      if (/^-{0,2}[a-z][\w-]*$/.test(property)) {
        found.push({ property, value: statement.slice(colon + 1), startLine, endLine: line });
      }
    }
    text = '';
    startLine = 0;
  };
  for (const char of code) {
    if (quote) {
      if (char === quote) quote = '';
    } else if (char === '"' || char === "'") {
      quote = char;
    } else if (char === '{') {
      text = '';
      startLine = 0;
      continue;
    } else if (char === ';' || char === '}') {
      flush();
      continue;
    }
    if (startLine === 0 && char.trim() !== '') startLine = line;
    text += char;
    if (char === '\n') line += 1;
  }
  return found;
}

export function findCssViolations(path, source) {
  const { code, commentLines } = maskComments(source);
  const codeLines = code.split('\n');
  const isCommentOnly = (line) =>
    line >= 1 && codeLines[line - 1].trim() === '' && commentLines.has(line);
  const violations = [];
  for (const { property, value, startLine, endLine } of declarations(code)) {
    if (colorLiteral.test(value.replace(urlCall, 'url()'))) {
      violations.push({
        path,
        line: startLine,
        rule: 'color-literal',
        reason: `${property}에 색 리터럴을 쓰지 않는다. var(--color-*) 토큰을 쓴다.`,
      });
    }
    if (!lengthProperty.test(property) || !hasRawLength(value)) continue;
    let explained = isCommentOnly(startLine - 1);
    for (let line = startLine; line <= endLine; line += 1) explained ||= commentLines.has(line);
    if (!explained) {
      violations.push({
        path,
        line: startLine,
        rule: 'raw-length',
        reason: `${property}에 직접 길이를 쓰지 않는다. 토큰을 쓰거나 사유 주석을 단다.`,
      });
    }
  }
  return violations;
}

function checkAll() {
  const files = readdirSync(join(webRoot, 'src'), { recursive: true })
    .map((file) => `src/${file.split('\\').join('/')}`)
    .filter(isChecked)
    .sort();
  const violations = files.flatMap((file) =>
    findCssViolations(file, readFileSync(join(webRoot, file), 'utf8')),
  );
  for (const { path, line, rule, reason } of violations) {
    console.error(`${path}:${line} [${rule}] ${reason}`);
  }
  if (violations.length > 0) return 1;
  console.log(`디자인 토큰 OK (${files.length} files)`);
  return 0;
}

if (
  process.argv[1] &&
  realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url))
) {
  process.exitCode = checkAll();
}
