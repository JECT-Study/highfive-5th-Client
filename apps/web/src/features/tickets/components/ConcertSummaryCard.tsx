import type { TicketPage } from '../api/ticketsApi';
import { summaryLine } from '../ticketText';
import styles from './ConcertSummaryCard.module.css';

/** Figma `TicketSummaryCard`: 신청 중인 공연 (포스터 + 제목 + 날짜·장소) */
export function ConcertSummaryCard({ page }: { page: TicketPage }) {
  return (
    <div className={styles.wrapper}>
      <div className={styles.card}>
        {page.concert.posterImageUrl ? (
          <img className={styles.poster} src={page.concert.posterImageUrl} alt="" />
        ) : (
          <span className={styles.poster} aria-hidden="true" />
        )}
        <div className={styles.text}>
          <p className={styles.title}>{page.concert.title}</p>
          <p className={styles.line}>{summaryLine(page)}</p>
        </div>
      </div>
    </div>
  );
}
