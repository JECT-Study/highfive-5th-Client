import { useRef, useState } from 'react';
import { generatePath, useLocation, useNavigate, useParams } from 'react-router';
import { routes } from '../../../app/routes';
import { Button } from '../../../shared/ui/Button';
import { TextField } from '../../../shared/ui/TextField';
import { formatPhone, isMobilePhone } from '../../../shared/utils/phone';
import type { MyTicket, TicketPage } from '../api/ticketsApi';
import { ConcertSummaryCard } from '../components/ConcertSummaryCard';
import { MyTicketView, NoRecordView } from '../components/MyTicketView';
import { PageStatus } from '../components/PageStatus';
import { PinField } from '../components/PinField';
import { TopBar } from '../components/TopBar';
import { useMyTicketLookup, type MyTicketFailure } from '../hooks/useMyTicketLookup';
import { useTicketPage } from '../hooks/useTicketPage';
import styles from './MyTicketPage.module.css';

type View =
  | { kind: 'form' }
  | { kind: 'ticket'; ticket: MyTicket }
  /** BOOKING_006 */
  | { kind: 'noRecord' }
  /** TICKET_001 */
  | { kind: 'notFound' };

/** 입력칸 아래 빨간 안내. 예매 기록 없음·페이지 없음은 화면을 바꾼다 */
const failureText: Record<Exclude<MyTicketFailure, 'noRecord' | 'notFound'>, string> = {
  mismatch: '휴대폰 번호 또는 비밀번호가 맞지 않아요. 다시 입력해 주세요.',
  locked: '비밀번호를 5번 틀려 30분 동안 조회할 수 없어요. 잠시 후 다시 시도해 주세요.',
  invalid: '휴대폰 번호와 비밀번호 4자리를 확인해 주세요.',
  network: '네트워크 상태를 확인하고 다시 시도해 주세요.',
};

/** 내 티켓 조회 (spec 38, Figma 2222:138836): 신청할 때 쓴 번호와 비밀번호로 본인 티켓을 본다 */
export function MyTicketPage() {
  const { slug = '' } = useParams();
  const { state, reload } = useTicketPage(slug);

  return (
    <main className={styles.page}>
      {state.status === 'ready' ? (
        <MyTicketFlow page={state.page} />
      ) : (
        <PageStatus state={state} onRetry={reload} />
      )}
    </main>
  );
}

function MyTicketFlow({ page }: { page: TicketPage }) {
  const navigate = useNavigate();
  const location = useLocation();
  const { lookup, pending } = useMyTicketLookup(page.slug);
  const pinRef = useRef<HTMLInputElement>(null);
  const [phone, setPhone] = useState('');
  // 비밀번호는 이 화면 메모리에만 둔다. 티켓을 본 뒤 돌아오면 지운다
  const [pin, setPin] = useState('');
  const [failure, setFailure] = useState<keyof typeof failureText | null>(null);
  const [view, setView] = useState<View>({ kind: 'form' });
  const concertPath = generatePath(routes.ticketPage, { slug: page.slug });

  const mismatch = failure === 'mismatch';
  const canSubmit = mismatch || (isMobilePhone(phone) && pin.length === 4);

  const backToForm = () => {
    setPin('');
    setFailure(null);
    setView({ kind: 'form' });
  };

  // 이 사이트 안의 이전 기록이 없으면(링크로 바로 들어옴) 공연 페이지로
  const leave = () => {
    if (location.key !== 'default') navigate(-1);
    else navigate(concertPath, { replace: true });
  };

  const retry = () => {
    setPin('');
    setFailure(null);
    pinRef.current?.focus();
  };

  const submit = async () => {
    if (mismatch) {
      retry();
      return;
    }
    setFailure(null);
    const outcome = await lookup({ phone, password: pin });
    if (!outcome) return;
    if (outcome.ok) {
      setView({ kind: 'ticket', ticket: outcome.ticket });
      return;
    }
    if (outcome.failure === 'noRecord') setView({ kind: 'noRecord' });
    else if (outcome.failure === 'notFound') setView({ kind: 'notFound' });
    else setFailure(outcome.failure);
  };

  if (view.kind === 'notFound')
    return <PageStatus state={{ status: 'notFound' }} onRetry={leave} />;
  if (view.kind === 'ticket') {
    return (
      <>
        <TopBar title="내 티켓" onBack={backToForm} />
        <MyTicketView ticket={view.ticket} posterImageUrl={page.concert.posterImageUrl} />
      </>
    );
  }
  if (view.kind === 'noRecord') {
    return (
      <>
        <TopBar title="내 티켓" onBack={backToForm} />
        <NoRecordView page={page} />
      </>
    );
  }

  return (
    <>
      <TopBar title="내 티켓 조회" onBack={leave} />
      <ConcertSummaryCard page={page} />
      <form
        className={styles.form}
        onSubmit={(event) => {
          event.preventDefault();
          if (canSubmit && !pending) void submit();
        }}
      >
        <h2 className={styles.headline}>
          신청할 때 입력한 정보로
          <br />내 티켓을 확인해요
        </h2>
        <label className={styles.field}>
          <span className={styles.label}>휴대폰 번호</span>
          <TextField
            type="tel"
            inputMode="numeric"
            autoComplete="tel"
            placeholder="010-0000-0000"
            value={phone}
            invalid={mismatch}
            disabled={pending}
            onChange={(event) => {
              setPhone(formatPhone(event.target.value));
              setFailure(null);
            }}
          />
        </label>
        <div className={styles.field}>
          <span className={styles.label} aria-hidden="true">
            비밀번호 4자리
          </span>
          <PinField
            label="비밀번호 4자리"
            value={pin}
            invalid={mismatch}
            disabled={pending}
            inputRef={pinRef}
            onChange={(value) => {
              setPin(value);
              setFailure(null);
            }}
          />
          {failure && (
            <p className={styles.error} role="alert">
              {failureText[failure]}
            </p>
          )}
        </div>
        <div className={styles.bottom}>
          <Button type="submit" disabled={!canSubmit} loading={pending}>
            {mismatch ? '다시 시도' : '내 티켓 보기'}
          </Button>
        </div>
      </form>
    </>
  );
}
