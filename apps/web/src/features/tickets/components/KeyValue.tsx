import type { ReactNode } from 'react';
import styles from './KeyValue.module.css';

/** Figma `KeyValue`: 고정폭 라벨 + 값 (공연 정보, 티켓, 문의). `strong`이면 값을 굵게 */
export function KeyValue({
  label,
  strong = false,
  children,
}: {
  label: string;
  strong?: boolean;
  children: ReactNode;
}) {
  return (
    <div className={styles.row}>
      <dt className={styles.label}>{label}</dt>
      <dd className={[styles.value, strong && styles.strong].filter(Boolean).join(' ')}>
        {children}
      </dd>
    </div>
  );
}
