import type { ReactNode } from 'react';
import { Button } from '../../../shared/ui/Button';
import { Notice } from '../../../shared/ui/Notice';
import {
  formatDate,
  formatMonthDayTime,
  formatShortDate,
  formatTime,
} from '../../../shared/utils/formatDate';
import { formatMoney } from '../../../shared/utils/formatMoney';
import type { MyTicket, TicketPage } from '../api/ticketsApi';
import circleCheck from '../assets/circleCheck32.svg';
import clock from '../assets/clock32.svg';
import xCircle from '../assets/xCircle32.svg';
import { useCopy } from '../../../shared/hooks/useCopy';
import { ContactCard } from './ContactCard';
import styles from './MyTicketView.module.css';
import { QrTicketCard } from './QrTicketCard';

type BadgeTone = 'caution' | 'strong' | 'neutral' | 'danger' | 'muted';

/** 상단 배지. 보라(Figma purple-200/900)는 토큰이 없어 공통 Tag `filled`와 같은 색을 쓴다 */
function badgeOf(ticket: MyTicket): { label: string; tone: BadgeTone } {
  switch (ticket.status) {
    case 'PAYMENT_PENDING':
      return { label: '입금 대기', tone: 'caution' };
    case 'PAID':
      return { label: ticket.free ? '신청 완료' : '입금 완료', tone: 'strong' };
    case 'ONSITE':
      return { label: '현장 결제', tone: 'strong' };
    case 'ENTERED':
      return { label: '입장 완료', tone: 'neutral' };
    case 'CANCELED':
      if (ticket.refund === 'IN_PROGRESS') return { label: '환불 처리중', tone: 'danger' };
      if (ticket.refund === 'DONE') return { label: '환불 완료', tone: 'muted' };
      return { label: '취소 완료', tone: 'danger' };
  }
}

/** Figma `TicketSummary` 큰 카드 (2188:24948): 포스터 + 제목 + 일시 + 장소·매수 + 상태 배지 */
function TicketSummary({
  title,
  schedule,
  detail,
  posterImageUrl,
  badge,
}: {
  title: string;
  schedule: string;
  detail: string;
  posterImageUrl: string | null;
  badge: { label: string; tone: BadgeTone };
}) {
  return (
    <div className={styles.summary}>
      {posterImageUrl ? (
        <img className={styles.poster} src={posterImageUrl} alt="" />
      ) : (
        <span className={styles.poster} aria-hidden="true" />
      )}
      <div className={styles.summaryText}>
        <p className={styles.summaryTitle}>{title}</p>
        <p className={styles.summarySchedule}>{schedule}</p>
        <p className={styles.summaryDetail}>{detail}</p>
      </div>
      <span className={[styles.badge, styles[badge.tone]].join(' ')}>{badge.label}</span>
    </div>
  );
}

/** Figma `StateCard` (2188:24961): 아이콘 + 제목 + 설명 */
function StateCard({
  icon,
  title,
  children,
}: {
  icon?: string;
  title: string;
  children?: ReactNode;
}) {
  return (
    <section className={[styles.stateCard, !icon && styles.stateCardPlain].join(' ')}>
      {icon && <img className={styles.stateIcon} src={icon} alt="" width={32} height={32} />}
      <h2 className={styles.stateTitle}>{title}</h2>
      {children}
    </section>
  );
}

/** Figma `InfoRow` (2188:24984): 라벨 - 값 (+ 복사) */
function InfoRow({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className={styles.infoRow}>
      <dt className={styles.infoLabel}>{label}</dt>
      <dd className={styles.infoValue}>{children}</dd>
    </div>
  );
}

function CopyButton({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <Button variant="weak" size="small" aria-label={label} onClick={onClick}>
      복사
    </Button>
  );
}

/** 입금 대기 (Figma 2222:138889): 입금 안내 + 입금 정보 */
function PendingPayment({ ticket }: { ticket: MyTicket }) {
  const { copy, message } = useCopy();
  const account = ticket.account;
  return (
    <>
      <StateCard icon={clock} title="입금 확인을 기다리고 있어요">
        <p className={styles.stateText}>입금이 확인되면 이 화면에 QR이 열려요.</p>
        <p className={styles.stateSub}>보통 하루 안에 확인돼요.</p>
      </StateCard>
      {account && (
        <section className={styles.payment}>
          <h2 className={styles.sectionTitle}>입금 정보</h2>
          <dl className={styles.infoBox}>
            <InfoRow label="입금 금액">
              <span className={styles.amount}>{formatMoney(ticket.amount)}</span>
              <CopyButton
                label="입금 금액 복사"
                onClick={() => copy(String(ticket.amount), '입금 금액을 복사했어요.')}
              />
            </InfoRow>
            <InfoRow label="입금 계좌">
              <span className={styles.strongValue}>
                {`${account.bankName} ${account.accountNumber}`}
              </span>
              <CopyButton
                label="입금 계좌 복사"
                onClick={() =>
                  copy(`${account.bankName} ${account.accountNumber}`, '입금 계좌를 복사했어요.')
                }
              />
            </InfoRow>
            <InfoRow label="예금주">
              <span className={styles.strongValue}>{account.accountHolder}</span>
            </InfoRow>
            <InfoRow label="입금자명">
              <span className={styles.strongValue}>{ticket.depositorName}</span>
            </InfoRow>
          </dl>
        </section>
      )}
      {message && (
        <div className={styles.toast} role="status">
          <Notice>{message}</Notice>
        </div>
      )}
    </>
  );
}

/** 입금·입장 정보 (Figma TicketInfo). 입금 확인 일시·초대 밴드는 응답에 없어 보이지 않는다 */
function TicketInfo({ ticket }: { ticket: MyTicket }) {
  const payment = ticket.free
    ? '무료'
    : ticket.payType === 'ONSITE'
      ? `${formatMoney(ticket.amount)} | 현장 결제`
      : formatMoney(ticket.amount);
  return (
    <dl className={styles.ticketInfo}>
      <InfoRow label="입금">
        <span className={styles.strongValue}>{payment}</span>
      </InfoRow>
      <InfoRow label="입장">
        <span
          className={styles.strongValue}
        >{`${ticket.enteredCount} / ${ticket.quantity}명`}</span>
      </InfoRow>
      <InfoRow label="취소 마감일">
        <span className={styles.strongValue}>{deadlineText(ticket)}</span>
      </InfoRow>
    </dl>
  );
}

/** 취소 마감 `10.10 (토) 23:59` */
function deadlineText(ticket: MyTicket): string {
  return `${formatShortDate(ticket.cancelDeadline)} ${formatTime(ticket.cancelDeadline)}`;
}

/**
 * 하단 취소 버튼. 종류는 서버의 `cancelAction`을 따른다 (REFUND 취소/환불하기, CANCEL 취소하기, NONE 숨김).
 * 입장한 티켓은 버튼을 끄고(Figma 2222:138931), 취소 마감이 지나면 끄고 주최 측 연락처를 보여 준다 (2222:139247).
 */
function CancelBlock({
  ticket,
  pending,
  onCancel,
}: {
  ticket: MyTicket;
  pending: boolean;
  onCancel: () => void;
}) {
  if (ticket.status === 'CANCELED') return null;
  if (ticket.cancelAction === 'NONE') {
    if (ticket.enteredCount === 0) return null;
    return (
      <div className={styles.cancel}>
        <Button disabled>입장한 티켓이 있어 취소할 수 없어요</Button>
      </div>
    );
  }
  const label = ticket.cancelAction === 'REFUND' ? '취소/환불하기' : '취소하기';
  if (ticket.cancelDeadlinePassed) {
    return (
      <div className={styles.cancel}>
        <Button disabled>{label}</Button>
        <div className={styles.cancelNotice}>
          <p className={styles.cancelError}>
            {`취소 마감(${formatMonthDayTime(ticket.cancelDeadline)})이 지나 앱에서 취소할 수 없어요.`}
          </p>
          <p className={styles.stateText}>필요하면 주최 측에 직접 문의해 주세요.</p>
        </div>
        <ContactCard contact={ticket.contact} />
      </div>
    );
  }
  return (
    <div className={styles.cancel}>
      <Button variant="weak" loading={pending} onClick={onCancel}>
        {label}
      </Button>
      {ticket.status === 'PAYMENT_PENDING' && (
        <p className={styles.stateSub}>입금 전 취소는 환불할 금액이 없어요.</p>
      )}
    </div>
  );
}

/** 취소한 신청 (Figma 취소된 티켓 2222:139182·139201, 환불 완료 2222:139220) */
function CanceledDetails({ ticket }: { ticket: MyTicket }) {
  if (ticket.refund === 'DONE') {
    return (
      <>
        <StateCard icon={circleCheck} title="환불이 완료됐어요">
          <p className={styles.stateText}>취소된 티켓이라 QR은 더 이상 표시되지 않아요.</p>
        </StateCard>
        <section className={styles.payment}>
          <h2 className={styles.sectionTitle}>환불 내역</h2>
          <dl className={styles.infoBox}>
            <InfoRow label="환불 금액">
              <span className={styles.strongValue}>
                {`${formatMoney(ticket.amount)} (${ticket.quantity}매)`}
              </span>
            </InfoRow>
            {ticket.canceledAt && (
              <InfoRow label="취소 요청">
                <span className={styles.strongValue}>{formatMonthDayTime(ticket.canceledAt)}</span>
              </InfoRow>
            )}
            <InfoRow label="환불 방법">
              <span className={styles.strongValue}>주최 측 계좌이체</span>
            </InfoRow>
          </dl>
        </section>
        <section className={styles.section}>
          <h2 className={styles.sectionTitle}>환불을 받지 못했나요?</h2>
          <p className={styles.stateText}>입금 내역을 확인한 뒤 주최 측에 문의해 주세요.</p>
        </section>
        <ContactCard contact={ticket.contact} />
      </>
    );
  }
  return (
    <>
      <StateCard icon={xCircle} title="취소된 티켓이에요">
        <p className={styles.stateText}>QR은 더 이상 사용할 수 없어요.</p>
        {ticket.canceledAt && (
          <p className={styles.stateText}>{`${formatMonthDayTime(ticket.canceledAt)} 취소`}</p>
        )}
      </StateCard>
      {ticket.refund === 'IN_PROGRESS' && (
        <>
          <section className={styles.section}>
            <h2 className={styles.sectionTitle}>환불 문의</h2>
            <p className={styles.stateText}>
              환불은 주최 측이 직접 송금해요. 시간이 걸릴 수 있어요.
            </p>
          </section>
          <ContactCard contact={ticket.contact} />
        </>
      )}
    </>
  );
}

/** 조회한 내 티켓. 입금 대기는 입금 안내, 입금 완료·현장·입장은 1매당 QR, 취소는 취소·환불 상태를 보여 준다 */
export function MyTicketView({
  ticket,
  posterImageUrl,
  cancelling,
  onCancel,
}: {
  ticket: MyTicket;
  posterImageUrl: string | null;
  /** 취소 요청 중 */
  cancelling: boolean;
  /** 취소 확인 팝업을 연다 */
  onCancel: () => void;
}) {
  const { concert } = ticket;
  return (
    <div className={styles.content}>
      <TicketSummary
        title={concert.title}
        schedule={`${formatDate(concert.performDate)} ${formatTime(concert.startTime)}`}
        detail={`${concert.place} | ${ticket.quantity}매`}
        posterImageUrl={posterImageUrl}
        badge={badgeOf(ticket)}
      />
      {ticket.status === 'PAYMENT_PENDING' && <PendingPayment ticket={ticket} />}
      {ticket.status === 'CANCELED' && <CanceledDetails ticket={ticket} />}
      {ticket.tickets.length > 0 && ticket.status !== 'CANCELED' && (
        <>
          <QrTicketCard tickets={ticket.tickets} concertTitle={concert.title} />
          <TicketInfo ticket={ticket} />
        </>
      )}
      <CancelBlock ticket={ticket} pending={cancelling} onCancel={onCancel} />
    </div>
  );
}

/** 예매 기록 없음 (Figma 2222:138879). 신청 내역이 없어 공연 정보만 보여 준다 */
export function NoRecordView({ page }: { page: TicketPage }) {
  const { concert } = page;
  return (
    <div className={styles.content}>
      <TicketSummary
        title={concert.title}
        schedule={`${formatDate(concert.performDate)} ${formatTime(concert.startTime)}`}
        detail={
          concert.place?.trim() || concert.address?.trim() || concert.region?.trim() || '장소 미정'
        }
        posterImageUrl={concert.posterImageUrl}
        badge={{ label: '미확인', tone: 'neutral' }}
      />
      <StateCard title="예매 기록이 없어요">
        <p className={styles.stateText}>뒤로 돌아가서 예매를 진행해주세요.</p>
      </StateCard>
    </div>
  );
}
