import type { ReactNode } from 'react';
import { matchPath, useNavigation } from 'react-router';
import { PageStatus } from '../features/tickets/components/PageStatus';
import { FormPageSkeleton } from '../features/tickets/components/TicketPageSkeleton';
import styles from './RouteFallback.module.css';
import hidden from '../shared/ui/visuallyHidden.module.css';
import { routes } from './routes';

/**
 * 지연 로딩 조각을 받는 동안 보여 주는 대기 화면. 조각을 받은 뒤 공연 정보를 기다릴 때와 같은 폼 골격을 그리고,
 * 안내는 busy 없는 status 하나로 읽기 도구에만 남긴다
 */
export function RouteFallback() {
  return (
    <main className={styles.page}>
      <p role="status" aria-label="화면을 불러오고 있어요" className={hidden.visuallyHidden}>
        불러오는 중이에요
      </p>
      <FormPageSkeleton />
    </main>
  );
}

/** 지연 로딩 조각을 못 받았을 때의 오류 안내. 사용자가 누를 때만 현재 주소를 다시 불러온다 */
export function RouteLoadError() {
  return (
    <main className={styles.page}>
      <PageStatus state={{ status: 'error' }} onRetry={() => window.location.reload()} />
    </main>
  );
}

const lazyRoutePaths = [routes.ticketApply, routes.myTicket];

/**
 * 정적 화면에서 지연 로딩 화면으로 이동하는 동안 대기 안내를 보인다.
 * 원래 화면은 마운트한 채 숨겨서, 이동이 취소돼도 입력과 조회 결과가 남는다.
 */
export function PendingLazyRoute({ children }: { children: ReactNode }) {
  const navigation = useNavigation();
  const pending =
    navigation.state === 'loading' &&
    lazyRoutePaths.some((path) => matchPath(path, navigation.location.pathname));

  return (
    <>
      <div hidden={pending}>{children}</div>
      {pending && <RouteFallback />}
    </>
  );
}
