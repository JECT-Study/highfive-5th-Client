import { mkdirSync, writeFileSync } from 'node:fs';

const statements = [];
for (const [variable, packageName] of [
  ['PLAY_APP_SHA256', 'com.ject.highfive'],
  ['PLAY_APP_DEV_SHA256', 'com.ject.highfive.dev'],
]) {
  const value = process.env[variable]?.trim();
  if (!value) {
    console.warn(
      `::warning::${variable} 미설정으로 ${packageName}의 Android 앱 링크를 제외합니다.`,
    );
    continue;
  }
  if (!/^(?:[\da-f]{64}|(?:[\da-f]{2}:){31}[\da-f]{2})$/i.test(value)) {
    throw new Error(`${variable}에 Play 앱 서명 인증서의 SHA-256 지문을 입력해 주세요.`);
  }
  const fingerprint = value
    .toUpperCase()
    .match(/[\dA-F]{2}/g)
    .join(':');
  statements.push({
    relation: ['delegate_permission/common.handle_all_urls'],
    target: {
      namespace: 'android_app',
      package_name: packageName,
      sha256_cert_fingerprints: [fingerprint],
    },
  });
}

mkdirSync('dist/.well-known', { recursive: true });
writeFileSync('dist/.well-known/assetlinks.json', JSON.stringify(statements, null, 2) + '\n');
