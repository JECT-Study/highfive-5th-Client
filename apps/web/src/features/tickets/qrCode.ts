import { create } from 'qrcode';

// 입장 QR. 앱 입장 스캐너가 QR의 값(rawValue)을 그대로 qrToken으로 보내므로 토큰만 담는다.

/** QR 둘레의 흰 여백 칸 수 (스캔 표준 권장 4) */
const quietZone = 4;

/** 칸 하나를 1×1로 그린 SVG path. 화면 크기는 viewBox로 맞춘다 */
export function qrPath(token: string): { size: number; path: string } {
  const { modules } = create(token, { errorCorrectionLevel: 'M' });
  let path = '';
  for (let row = 0; row < modules.size; row += 1) {
    for (let col = 0; col < modules.size; col += 1) {
      if (modules.get(row, col)) path += `M${col} ${row}h1v1h-1z`;
    }
  }
  return { size: modules.size, path };
}

/** 사진첩에 넣을 수 있게 PNG로 내려받는다. 색은 화면과 같은 고정 흑백 토큰을 쓴다 */
export async function saveQrImage(token: string, fileName: string): Promise<void> {
  const { modules } = create(token, { errorCorrectionLevel: 'M' });
  const scale = 12;
  const length = (modules.size + quietZone * 2) * scale;
  const canvas = document.createElement('canvas');
  canvas.width = length;
  canvas.height = length;
  const context = canvas.getContext('2d');
  if (!context) throw new Error('canvas 2d를 쓸 수 없어요');

  const colors = getComputedStyle(document.documentElement);
  context.fillStyle = colors.getPropertyValue('--color-static-white').trim();
  context.fillRect(0, 0, length, length);
  context.fillStyle = colors.getPropertyValue('--color-static-black').trim();
  for (let row = 0; row < modules.size; row += 1) {
    for (let col = 0; col < modules.size; col += 1) {
      if (modules.get(row, col)) {
        context.fillRect((col + quietZone) * scale, (row + quietZone) * scale, scale, scale);
      }
    }
  }

  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/png'));
  if (!blob) throw new Error('QR 이미지를 만들지 못했어요');
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = fileName;
  link.click();
  URL.revokeObjectURL(url);
}
