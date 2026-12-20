import { useEffect, useId, type ReactNode } from 'react';
import styles from './BottomSheet.module.css';
import hidden from './visuallyHidden.module.css';

type BottomSheetProps = {
  open: boolean;
  /** 화면 읽기 프로그램이 읽는 시트 이름. 보이는 제목은 `children`에 둔다 */
  label: string;
  /** 바깥 누르기, Esc */
  onClose: () => void;
  children: ReactNode;
};

/**
 * Figma `BottomSheet`: 아래에서 올라오는 시트 (손잡이 + 내용).
 * 열림 여부는 화면이 `open`으로 정하고, 닫기 버튼 같은 행동은 `children`에 둔다.
 */
export function BottomSheet({ open, label, onClose, children }: BottomSheetProps) {
  const labelId = useId();

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    document.addEventListener('keydown', onKeyDown);
    return () => document.removeEventListener('keydown', onKeyDown);
  }, [open, onClose]);

  if (!open) return null;

  return (
    <div className={styles.backdrop} onClick={onClose}>
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby={labelId}
        className={styles.sheet}
        onClick={(event) => event.stopPropagation()}
      >
        <span id={labelId} className={hidden.visuallyHidden}>
          {label}
        </span>
        <div className={styles.handle} aria-hidden="true" />
        <div className={styles.content}>{children}</div>
      </div>
    </div>
  );
}
