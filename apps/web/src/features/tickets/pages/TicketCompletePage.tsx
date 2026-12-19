import type { ReactNode } from 'react';
import { generatePath, Navigate, useLocation, useNavigate, useParams } from 'react-router';
import { routes } from '../../../app/routes';
import { Button } from '../../../shared/ui/Button';
import { Notice } from '../../../shared/ui/Notice';
import { formatMeridiemTime, formatShortDate } from '../../../shared/utils/formatDate';
import { formatMoney } from '../../../shared/utils/formatMoney';
import { formatPhone } from '../../../shared/utils/phone';
import type { BookingResult, BookingStatus } from '../api/ticketsApi';
import { readCompletion } from '../applyCompletion';
import check from '../assets/check60.svg';
import { TopBar } from '../components/TopBar';
import { useCopy } from '../../../shared/hooks/useCopy';
import styles from './TicketCompletePage.module.css';

const statusLabel: Partial<Record<BookingStatus, string>> = {
  PAYMENT_PENDING: '입금 대기',
  // Figma 현장결제(2216:136720)는 `입금 대기`지만 서버 상태가 ONSITE라 현장 결제로 보인다
  ONSITE: '현장 결제',
  PAID: '신청 완료',
};

/** 신청 완료 (Figma 온라인 2216:136680, 현장 2216:136720). 신청 화면이 넘긴 결과가 없으면 공연 페이지로 */
export function TicketCompletePage() {
  const { slug = '' } = useParams();
  const location = useLocation();
  const completion = readCompletion(location.state);
  const concertPath = generatePath(routes.ticketPage, { slug });

  if (!completion) return <Navigate to={concertPath} replace />;
  return (
    <CompleteContent
      slug={slug}
      result={completion.result}
      schedule={`${formatShortDate(completion.performDate)} ${formatMeridiemTime(completion.startTime)}`}
    />
  );
}

function CompleteContent({
  slug,
  result,
  schedule,
}: {
  slug: string;
  result: BookingResult;
  schedule: string;
}) {
  const navigate = useNavigate();
  const { copy, message } = useCopy();
  const concertPath = generatePath(routes.ticketPage, { slug });
  const { summary } = result;
  const onsite = result.status === 'ONSITE';
  const pending = result.status === 'PAYMENT_PENDING';

  return (
    <main className={styles.page}>
      <TopBar title="신청 완료" onBack={() => navigate(concertPath, { replace: true })} />

      <section className={styles.hero}>
        <img src={check} alt="" width={55} height={55} className={styles.check} />
        <h2 className={styles.title}>
          신청이 접수됐어요.
          <br />
          {pending && '아래 계좌로 입금해 주세요.'}
          {onsite && '공연 당일 현장에서 결제해 주세요.'}
          {!pending && !onsite && '공연 당일 내 티켓을 보여 주세요.'}
        </h2>
        {(pending || onsite) && (
          <p className={styles.description}>
            입금이 확인되어야 예매가 확정되고 QR 티켓이 열려요.
            <br />
            입금자명과 금액을 그대로 맞춰 주세요.
          </p>
        )}
      </section>

      {pending && result.account && (
        <dl className={styles.table}>
          <TableRow label="입금 금액">
            <span className={styles.amount}>{formatMoney(result.amount)}</span>
            <CopyButton onClick={() => copy(String(result.amount), '입금 금액을 복사했어요.')} />
          </TableRow>
          <TableRow label="입금 계좌">
            <span>{`${result.account.bankName} ${result.account.accountNumber}`}</span>
            <CopyButton
              onClick={() =>
                copy(
                  `${result.account?.bankName} ${result.account?.accountNumber}`,
                  '입금 계좌를 복사했어요.',
                )
              }
            />
          </TableRow>
          <TableRow label="예금주">{result.account.accountHolder}</TableRow>
          <TableRow label="입금자명">{result.depositorName}</TableRow>
        </dl>
      )}

      {onsite && (
        <>
          <dl className={styles.table}>
            <TableRow label="결제할 금액">
              <span className={styles.onsiteAmount}>{formatMoney(result.amount)}</span>
            </TableRow>
            <TableRow label="결제 방법">공연 당일 현장 계좌이체</TableRow>
            <TableRow label="입금자명">{result.depositorName}</TableRow>
          </dl>
          <div className={styles.onsiteNotice}>
            <p className={styles.onsiteNoticeTitle}>
              입금할 계좌는 공연 당일 공연장에서 안내해 드려요.
            </p>
            <p className={styles.onsiteNoticeText}>입금자명과 금액을 그대로 맞춰 주세요.</p>
          </div>
        </>
      )}

      <section className={styles.history}>
        <h2 className={styles.historyTitle}>신청 내역</h2>
        <dl className={styles.rows}>
          <HistoryRow label="공연">{schedule}</HistoryRow>
          <HistoryRow label="매수">{`${summary.quantity}매`}</HistoryRow>
          <HistoryRow label="초대 밴드">{summary.invitedBandName ?? '선택 안함'}</HistoryRow>
          <HistoryRow label="예매자">{`${summary.name} | ${formatPhone(summary.phone)}`}</HistoryRow>
          {!result.free && (
            <HistoryRow label="입금 시점">
              {result.payType === 'ONSITE' ? '공연 당일 현장' : '온라인'}
            </HistoryRow>
          )}
          {statusLabel[result.status] && (
            <HistoryRow label="상태">
              <span className={styles.badge}>{statusLabel[result.status]}</span>
            </HistoryRow>
          )}
        </dl>
      </section>

      <div className={styles.notice}>
        <Notice>내 티켓 조회하기로 예매내역을 다시 볼 수 있어요.</Notice>
      </div>

      <div className={styles.actions}>
        <Button onClick={() => navigate(generatePath(routes.myTicket, { slug }))}>
          내 티켓 조회하기
        </Button>
        <Button
          variant="weak"
          onClick={() => copy(`${window.location.origin}${concertPath}`, '신청 링크를 복사했어요.')}
        >
          링크 복사하기
        </Button>
      </div>

      {message && (
        <div className={styles.toast} role="status">
          <Notice>{message}</Notice>
        </div>
      )}
    </main>
  );
}

function TableRow({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className={styles.tableRow}>
      <dt className={styles.tableLabel}>{label}</dt>
      <dd className={styles.tableValue}>{children}</dd>
    </div>
  );
}

function HistoryRow({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className={styles.row}>
      <dt className={styles.rowLabel}>{label}</dt>
      <dd className={styles.rowValue}>{children}</dd>
    </div>
  );
}

function CopyButton({ onClick }: { onClick: () => void }) {
  return (
    <Button variant="weak" size="small" onClick={onClick}>
      복사
    </Button>
  );
}
