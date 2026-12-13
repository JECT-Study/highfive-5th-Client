import { Button } from '../../../shared/ui/Button';
import type { TicketPageState } from '../hooks/useTicketPage';
import styles from './PageStatus.module.css';

/** 공연 페이지를 아직 못 읽었을 때 (읽는 중·없는 링크·오류) 화면 가운데 안내 */
export function PageStatus({
  state,
  onRetry,
}: {
  state: Exclude<TicketPageState, { status: 'ready' }>;
  onRetry: () => void;
}) {
  if (state.status === 'loading') {
    return (
      <div className={styles.status} role="status">
        <p className={styles.description}>공연 정보를 불러오고 있어요.</p>
      </div>
    );
  }
  if (state.status === 'notFound') {
    return (
      <div className={styles.status}>
        <h1 className={styles.title}>신청 페이지를 찾을 수 없어요</h1>
        <p className={styles.description}>
          링크가 바뀌었거나 없는 페이지예요. 받은 링크를 다시 확인해 주세요.
        </p>
      </div>
    );
  }
  return (
    <div className={styles.status}>
      <h1 className={styles.title}>공연 정보를 불러오지 못했어요</h1>
      <p className={styles.description}>네트워크 상태를 확인하고 다시 시도해 주세요.</p>
      <Button variant="weak" size="medium" onClick={onRetry}>
        다시 시도
      </Button>
    </div>
  );
}
