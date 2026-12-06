import { existsSync, readFileSync, writeFileSync } from 'node:fs';

const root = new URL('../', import.meta.url);
const sourceFile = 'design/colors.json';
const check = process.argv.includes('--check');

function requireHex(value, location) {
  if (typeof value !== 'string' || !/^#[0-9a-f]{6}$/i.test(value)) {
    throw new Error(`${sourceFile} • ${location}: #RRGGBB 형식의 색이 필요합니다.`);
  }
  return value.slice(1);
}

function readRoles(roles, theme, palette) {
  return Object.entries(roles).map(([name, value]) => {
    const location = `${theme}.${name}`;
    let hex;
    let alpha = 1;
    let css;
    if (typeof value === 'string' && value.startsWith('$')) {
      const reference = value.slice(1);
      if (!Object.hasOwn(palette, reference)) {
        throw new Error(`${sourceFile} • ${location}: 팔레트에 ${value} 색이 없습니다.`);
      }
      hex = palette[reference].slice(1);
      css = `var(--${reference})`;
    } else if (value && typeof value === 'object') {
      hex = requireHex(value.hex, location);
      alpha = value.alpha;
      if (!Number.isFinite(alpha) || alpha < 0 || alpha > 1) {
        throw new Error(`${sourceFile} • ${location}: alpha는 0~1 사이의 수여야 합니다.`);
      }
      const rgb = hex.match(/../g).map((byte) => parseInt(byte, 16)).join(' ');
      css = `rgb(${rgb} / ${alpha})`;
    } else {
      hex = requireHex(value, location);
      css = `#${hex.toLowerCase()}`;
    }

    const field = name.replace(/-([a-z0-9])/g, (_, first) => first.toUpperCase());
    const alphaByte = Math.round(alpha * 255).toString(16).padStart(2, '0');
    const argb = (alphaByte + hex).toUpperCase();
    return { name, field, css, argb };
  });
}

function dartPalette(name, roles) {
  const fields = roles.map((r) => `  ${r.field}: Color(0x${r.argb}),`);
  return [`const ${name} = AppColors(`, ...fields, ');'].join('\n');
}

function cssRoles(roles) {
  return roles.map((r) => `  --color-${r.name}: ${r.css};`).join('\n');
}

function run() {
  if (process.argv.slice(2).some((arg) => arg !== '--check')) {
    throw new Error('사용법: node tools/generate-colors.mjs [--check]');
  }
  const { defaultTheme, palette, light, concertDark } = JSON.parse(readFileSync(new URL(sourceFile, root), 'utf8'));
  if (defaultTheme !== 'light' && defaultTheme !== 'concertDark') {
    throw new Error(`${sourceFile} • defaultTheme: light 또는 concertDark를 지정하세요.`);
  }
  for (const [group, entries] of Object.entries({ palette, light, concertDark })) {
    if (!entries || Array.isArray(entries) || typeof entries !== 'object') {
      throw new Error(`${sourceFile} • ${group}: 색 목록이 필요합니다.`);
    }
    for (const name of Object.keys(entries)) {
      if (!/^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/.test(name)) {
        throw new Error(`${sourceFile} • ${group}.${name}: 소문자·숫자·하이픈으로 이름을 지정하세요.`);
      }
    }
  }
  for (const [name, value] of Object.entries(palette)) {
    requireHex(value, `palette.${name}`);
  }
  for (const name of Object.keys(concertDark)) {
    if (!Object.hasOwn(light, name)) {
      throw new Error(`${sourceFile} • concertDark.${name}: light에 대응하는 역할이 없습니다.`);
    }
  }
  const lightRoles = readRoles(light, 'light', palette);
  const darkRoles = readRoles(concertDark, 'concertDark', palette);
  const overrides = new Map(darkRoles.map((role) => [role.name, role]));
  const effectiveDark = lightRoles.map((role) => overrides.get(role.name) ?? role);
  const paletteCss = Object.entries(palette).map(([name, value]) => `  --${name}: ${value.toLowerCase()};`);
  const header = `Generated from ${sourceFile} by tools/generate-colors.mjs.`;
  const dart = [
    `// ${header}`,
    "part of 'app_colors.dart';",
    '',
    `const appDefaultBrightness = Brightness.${defaultTheme === 'light' ? 'light' : 'dark'};`,
    '',
    dartPalette('_lightColors', lightRoles),
    '',
    dartPalette('_concertDarkColors', effectiveDark),
    '',
  ].join('\n');
  const css = [
    `/* ${header} */`,
    ':root {',
    '  color-scheme: light;',
    ...paletteCss,
    '',
    cssRoles(lightRoles),
    '}',
    '',
    ...(defaultTheme === 'concertDark' ? [':root,'] : []),
    "[data-theme='concert-dark'] {",
    '  color-scheme: dark;',
    cssRoles(darkRoles),
    '}',
    '',
  ].join('\n');

  const outputs = [
    ['apps/mobile/lib/shared/theme/app_color_palettes.generated.dart', dart],
    ['apps/web/src/shared/styles/colors.generated.css', css],
  ];
  for (const [path, contents] of outputs) {
    const target = new URL(path, root);
    if (existsSync(target) && readFileSync(target, 'utf8') === contents) continue;
    if (check) {
      console.error(`${path}: 생성 결과가 다릅니다. node tools/generate-colors.mjs 를 실행하세요.`);
      process.exitCode = 1;
    } else {
      writeFileSync(target, contents);
      console.log(path);
    }
  }
}

try {
  run();
} catch (error) {
  console.error(error instanceof SyntaxError ? `${sourceFile}: ${error.message}` : error.message);
  process.exitCode = 1;
}
