import styles from './RouteFallback.module.css';

/** 지연 로딩 조각을 받는 동안 보여 주는 대기 안내 */
export function RouteFallback() {
  return (
    <main className={styles.page}>
      <p role="status" aria-label="화면을 불러오고 있어요" className={styles.text}>
        불러오는 중이에요
      </p>
    </main>
  );
}
