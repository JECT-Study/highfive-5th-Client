import { useCallback, useEffect, useRef, useState } from 'react';

const messageDuration = 2000;

/** 클립보드에 복사하고 결과 안내를 잠깐 보여준다. 안내는 `message`가 사라질 때까지 화면이 띄운다 */
export function useCopy() {
  const [message, setMessage] = useState<string | null>(null);
  const timer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);

  useEffect(() => () => clearTimeout(timer.current), []);

  const copy = useCallback(async (text: string, done: string) => {
    let next = done;
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      next = '복사하지 못했어요. 길게 눌러 직접 복사해 주세요.';
    }
    clearTimeout(timer.current);
    setMessage(next);
    timer.current = setTimeout(() => setMessage(null), messageDuration);
  }, []);

  return { copy, message };
}
