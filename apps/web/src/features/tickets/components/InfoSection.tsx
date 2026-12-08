import type { ReactNode } from 'react';
import styles from './InfoSection.module.css';

/** 관객 공연 페이지의 구역 하나 (Figma 공연 소개·유의 사항·티켓…): 제목 + 내용 */
export function InfoSection({
  title,
  trailing,
  children,
}: {
  title: string;
  /** 제목 오른쪽 보조 글자 (예: `3팀`) */
  trailing?: string;
  children: ReactNode;
}) {
  return (
    <section className={styles.section}>
      <div className={styles.header}>
        <h2 className={styles.title}>{title}</h2>
        {trailing && <span className={styles.trailing}>{trailing}</span>}
      </div>
      {children}
    </section>
  );
}
