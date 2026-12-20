import { SectionDivider } from '../../../shared/ui/SectionDivider';
import { Skeleton } from '../../../shared/ui/Skeleton';
import styles from './TicketPageSkeleton.module.css';

/** 공연 페이지 골격 (시안 대기 중 임시): 머리줄, 포스터, 공연 정보, 구역 2개, 아래 고정 버튼 자리 */
export function ConcertPageSkeleton() {
  return (
    <div className={styles.screen} aria-hidden="true">
      <div className={styles.siteHeader}>
        <Skeleton className={styles.logo} />
        <Skeleton className={styles.headerLink} />
      </div>
      <div className={styles.body}>
        <Skeleton className={styles.poster} />
        <div className={styles.showInfo}>
          <Skeleton className={styles.tag} />
          <Skeleton className={styles.title} />
          <Skeleton className={styles.genres} />
          <div className={styles.rows}>
            <Skeleton className={styles.row} />
            <Skeleton className={styles.row} />
            <Skeleton className={styles.row} />
          </div>
        </div>
        <SectionSkeleton />
        <SectionSkeleton />
      </div>
      <div className={styles.concertBottom}>
        <Skeleton className={styles.myTicketLink} />
        <Skeleton className={styles.button} />
      </div>
    </div>
  );
}

/** 신청·내 티켓 조회 골격 (시안 대기 중 임시): 상단 바, 요약 카드, 입력 칸 3개, 아래 버튼 자리. 화면 코드를 받는 동안에도 쓴다 */
export function FormPageSkeleton() {
  return (
    <div className={styles.screen} aria-hidden="true">
      <div className={styles.topBar}>
        <Skeleton className={styles.backIcon} />
        <Skeleton className={styles.topTitle} />
      </div>
      <div className={styles.body}>
        <div className={styles.summaryWrapper}>
          <div className={styles.summary}>
            <Skeleton className={styles.summaryPoster} />
            <div className={styles.summaryText}>
              <Skeleton className={styles.summaryTitle} />
              <Skeleton className={styles.summaryLine} />
            </div>
          </div>
        </div>
        <div className={styles.fields}>
          <FieldSkeleton />
          <FieldSkeleton />
          <FieldSkeleton />
        </div>
      </div>
      <div className={styles.formBottom}>
        <Skeleton className={styles.button} />
      </div>
    </div>
  );
}

function SectionSkeleton() {
  return (
    <>
      <SectionDivider />
      <div className={styles.section}>
        <Skeleton className={styles.sectionTitle} />
        <Skeleton className={styles.line} />
        <Skeleton className={styles.shortLine} />
      </div>
    </>
  );
}

function FieldSkeleton() {
  return (
    <div className={styles.field}>
      <Skeleton className={styles.label} />
      <Skeleton className={styles.input} />
    </div>
  );
}
