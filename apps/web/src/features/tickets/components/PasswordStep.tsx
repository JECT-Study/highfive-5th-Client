import { useEffect, useRef, useState, type ReactNode } from 'react';
import styles from './PasswordStep.module.css';

const length = 4;
const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', 'back'] as const;

/**
 * 신청 3단계 (Figma 2216:136527·136578·136629): 숫자 4자리를 정하고 한 번 더 입력한다.
 * 두 값이 같으면 초록 안내와 함께 `onComplete`를 한 번 부르고, 다르면 빨간 안내 후 확인 값을 다시 받는다.
 * 비밀번호는 이 컴포넌트 상태에만 있고 저장·기록하지 않는다.
 */
export function PasswordStep({
  submitting,
  onComplete,
  title = '티켓 조회용 비밀번호를 정해주세요',
  description = '숫자 4자리예요. 내 티켓을 재조회할 때 필요해요.',
  banner,
}: {
  /** 요청 중에는 입력을 막는다 */
  submitting: boolean;
  onComplete: (password: string) => void;
  /** 처음 입력할 때 제목. 확인 입력은 `비밀번호를 한 번 더 입력해 주세요` */
  title?: string;
  description?: string;
  /** 제목 위 안내 (비밀번호 찾기의 `본인 인증이 완료됐어요`) */
  banner?: ReactNode;
}) {
  const [first, setFirst] = useState('');
  const [second, setSecond] = useState('');
  const confirming = first.length === length;
  const filled = confirming ? second : first;
  const result =
    confirming && second.length === length ? (second === first ? 'match' : 'mismatch') : null;

  const press = (key: (typeof keys)[number]) => {
    // 일치한 뒤에는 신청 결과를 기다린다. 다시 입력해야 하면 화면이 이 컴포넌트를 새로 만든다
    if (submitting || key === '' || result === 'match') return;
    if (key === 'back') {
      if (!confirming) setFirst(first.slice(0, -1));
      else if (second === '') setFirst(first.slice(0, -1));
      else setSecond(result === 'mismatch' ? '' : second.slice(0, -1));
      return;
    }
    if (!confirming) {
      setFirst(first + key);
      return;
    }
    // 틀린 뒤 다시 누르면 확인 값을 처음부터 받는다
    const next = result === 'mismatch' ? key : second + key;
    setSecond(next);
    if (next.length === length && next === first) onComplete(first);
  };

  // 실제 키보드(데스크톱)로도 입력할 수 있게 한다
  const pressRef = useRef(press);
  useEffect(() => {
    pressRef.current = press;
  });
  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (/^[0-9]$/.test(event.key)) pressRef.current(event.key as (typeof keys)[number]);
      else if (event.key === 'Backspace') pressRef.current('back');
    };
    document.addEventListener('keydown', onKeyDown);
    return () => document.removeEventListener('keydown', onKeyDown);
  }, []);

  return (
    <div className={styles.step}>
      {banner && <div className={styles.banner}>{banner}</div>}
      <div className={styles.intro}>
        <h2 className={styles.title}>{confirming ? '비밀번호를 한 번 더 입력해 주세요' : title}</h2>
        <p className={styles.description}>{description}</p>
      </div>

      <div className={styles.pin}>
        <div
          className={styles.boxes}
          role="img"
          aria-label={`${length}자리 중 ${filled.length}자리 입력`}
        >
          {Array.from({ length }, (_, index) => (
            <span
              key={index}
              className={[
                styles.box,
                result === 'mismatch' && styles.error,
                result === null && index === filled.length && styles.active,
              ]
                .filter(Boolean)
                .join(' ')}
            >
              {index < filled.length && <span className={styles.dot} />}
            </span>
          ))}
        </div>
        {result === 'mismatch' && (
          <p className={styles.mismatch} role="alert">
            비밀번호가 일치하지 않아요. 다시 입력해 주세요.
          </p>
        )}
        {result === 'match' && (
          <p className={styles.match} role="status">
            비밀번호가 일치합니다.
          </p>
        )}
      </div>

      <div className={styles.keypad}>
        {keys.map((key, index) =>
          key === '' ? (
            <span key={index} />
          ) : (
            <button
              key={key}
              type="button"
              className={styles.key}
              disabled={submitting}
              aria-label={key === 'back' ? '지우기' : undefined}
              onClick={() => press(key)}
            >
              {key === 'back' ? '⌫' : key}
            </button>
          ),
        )}
      </div>
    </div>
  );
}
