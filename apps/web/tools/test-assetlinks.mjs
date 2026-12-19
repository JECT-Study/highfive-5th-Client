import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';

function generate(t, env) {
  const cwd = mkdtempSync(join(tmpdir(), 'highfive-links-'));
  t.after(() => rmSync(cwd, { recursive: true }));
  const { status, stderr } = spawnSync(
    process.execPath,
    [join(import.meta.dirname, 'generate-assetlinks.mjs')],
    {
      cwd,
      env,
      encoding: 'utf8',
    },
  );
  const file = join(cwd, 'dist/.well-known/assetlinks.json');
  return {
    status,
    stderr,
    links: existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : null,
  };
}

const prod = Array(32).fill('AB').join(':');
const dev = Array(32).fill('CD').join(':');

test('운영과 개발 서명 지문을 각 패키지에 연결하고 대문자 콜론 형식으로 통일한다', (t) => {
  const { status, stderr, links } = generate(t, {
    PLAY_APP_SHA256: prod.toLowerCase(),
    PLAY_APP_DEV_SHA256: 'cd'.repeat(32),
  });
  assert.equal(status, 0);
  assert.equal(stderr, '');
  assert.deepEqual(
    links,
    [prod, dev].map((fingerprint, i) => ({
      relation: ['delegate_permission/common.handle_all_urls'],
      target: {
        namespace: 'android_app',
        package_name: i === 0 ? 'com.ject.highfive' : 'com.ject.highfive.dev',
        sha256_cert_fingerprints: [fingerprint],
      },
    })),
  );
});

test('미설정한 앱은 경고를 내고 다른 앱의 지문을 대신 쓰지 않는다', (t) => {
  const { status, stderr, links } = generate(t, { PLAY_APP_DEV_SHA256: dev });
  assert.equal(status, 0);
  assert.match(stderr, /::warning::PLAY_APP_SHA256/);
  assert.deepEqual(
    links.map((link) => link.target.package_name),
    ['com.ject.highfive.dev'],
  );
});

test('두 지문 모두 없으면 경고와 함께 빈 배열을 쓴다', (t) => {
  const { status, stderr, links } = generate(t, { PLAY_APP_SHA256: '  ', PLAY_APP_DEV_SHA256: '' });
  assert.equal(status, 0);
  assert.match(stderr, /::warning::PLAY_APP_SHA256/);
  assert.match(stderr, /::warning::PLAY_APP_DEV_SHA256/);
  assert.deepEqual(links, []);
});

test('설정된 값이 잘못되면 일부 앱만 게시하지 않고 생성을 실패시킨다', (t) => {
  for (const fingerprint of ['ab'.repeat(20), 'g'.repeat(64), dev.replace(':', '')]) {
    const { status, stderr, links } = generate(t, {
      PLAY_APP_SHA256: prod,
      PLAY_APP_DEV_SHA256: fingerprint,
    });
    assert.notEqual(status, 0);
    assert.match(stderr, /PLAY_APP_DEV_SHA256/);
    assert.equal(links, null);
  }
});
