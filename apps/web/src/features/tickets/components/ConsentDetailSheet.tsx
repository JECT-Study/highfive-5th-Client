import { useEffect, useId } from 'react';
import type { ConsentDocument } from '../consentText';
import { TopBar } from './TopBar';
import styles from './ConsentDetailSheet.module.css';

/** 동의 "보기": 화면 전체를 덮는 전문. 뒤로 버튼과 Esc로 닫는다 */
export function ConsentDetailSheet({
  document,
  onClose,
}: {
  document: ConsentDocument;
  onClose: () => void;
}) {
  const titleId = useId();

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    window.document.addEventListener('keydown', onKeyDown);
    return () => window.document.removeEventListener('keydown', onKeyDown);
  }, [onClose]);

  return (
    <div className={styles.sheet} role="dialog" aria-modal="true" aria-labelledby={titleId}>
      <div className={styles.inner}>
        <TopBar title="전문 보기" onBack={onClose} />
        <article className={styles.body}>
          <h2 id={titleId} className={styles.title}>
            {document.title}
          </h2>
          <dl className={styles.items}>
            {document.items.map((item) => (
              <div key={item.label} className={styles.item}>
                <dt className={styles.label}>{item.label}</dt>
                <dd className={styles.value}>{item.value}</dd>
              </div>
            ))}
          </dl>
          <p className={styles.note}>{document.note}</p>
        </article>
      </div>
    </div>
  );
}
