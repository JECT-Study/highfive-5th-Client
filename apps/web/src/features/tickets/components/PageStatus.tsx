import type { ReactNode } from 'react';
import { Button } from '../../../shared/ui/Button';
import type { TicketPageState } from '../hooks/useTicketPage';
import styles from './PageStatus.module.css';
import hidden from '../../../shared/ui/visuallyHidden.module.css';

const loadingText = '공연 정보를 불러오고 있어요.';

/**
 * 공연 페이지를 아직 못 읽었을 때 (읽는 중·없는 링크·오류) 화면 가운데 안내.
 * 읽는 중에 `skeleton`을 넘기면 안내는 읽기 도구에만 남기고 그 골격을 보인다.
 */
export function PageStatus({
  state,
  onRetry,
  skeleton,
}: {
  state: Exclude<TicketPageState, { status: 'ready' }>;
  onRetry: () => void;
  /** 읽는 중에 가운데 안내 대신 보일 화면 골격 */
  skeleton?: ReactNode;
}) {
  // 읽는 중 status에는 aria-busy를 붙이지 않는다. 붙이면 읽기 도구가 안내를 미룰 수 있다
  if (state.status === 'loading' && skeleton) {
    return (
      <>
        <p className={hidden.visuallyHidden} role="status">
          {loadingText}
        </p>
        {skeleton}
      </>
    );
  }
  if (state.status === 'loading') {
    return (
      <div className={styles.status} role="status">
        <p className={styles.description}>{loadingText}</p>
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
