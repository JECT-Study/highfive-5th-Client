import { useRef, useState } from 'react';
import { generatePath, useLocation, useNavigate, useParams } from 'react-router';
import { routes } from '../../../app/routes';
import { Button } from '../../../shared/ui/Button';
import { Dialog } from '../../../shared/ui/Dialog';
import { Notice } from '../../../shared/ui/Notice';
import { TextField } from '../../../shared/ui/TextField';
import { formatShortDate, formatTime } from '../../../shared/utils/formatDate';
import { formatPhone, isMobilePhone } from '../../../shared/utils/phone';
import type { MyTicket, TicketPage } from '../api/ticketsApi';
import info from '../assets/infoCircle24.svg';
import { CancelResultSheet } from '../components/CancelResultSheet';
import { ConcertSummaryCard } from '../components/ConcertSummaryCard';
import { MyTicketView, NoRecordView } from '../components/MyTicketView';
import { PageStatus } from '../components/PageStatus';
import { PasswordResetFlow } from '../components/PasswordResetFlow';
import { PinField } from '../components/PinField';
import { TopBar } from '../components/TopBar';
import { useMyTicket, type MyTicketFailure } from '../hooks/useMyTicket';
import { useTicketPage } from '../hooks/useTicketPage';
import styles from './MyTicketPage.module.css';

type View =
  | { kind: 'form' }
  | { kind: 'ticket'; ticket: MyTicket }
  /** BOOKING_006 */
  | { kind: 'noRecord' }
  /** TICKET_001 */
  | { kind: 'notFound' }
  /** 비밀번호를 잊으셨나요? */
  | { kind: 'reset' };

type FormFailure = 'mismatch' | 'locked' | 'invalid' | 'network';
type CancelFailure = 'notCancelable' | 'deadlinePassed' | 'invalid' | 'network';

/** 입력칸 아래 빨간 안내. 예매 기록 없음·페이지 없음은 화면을 바꾼다 */
const failureText: Record<FormFailure, string> = {
  mismatch: '휴대폰 번호 또는 비밀번호가 맞지 않아요. 다시 입력해 주세요.',
  locked: '비밀번호를 5번 틀려 30분 동안 조회할 수 없어요. 잠시 후 다시 시도해 주세요.',
  invalid: '휴대폰 번호와 비밀번호 4자리를 확인해 주세요.',
  network: '네트워크 상태를 확인하고 다시 시도해 주세요.',
};

/** 취소 실패 안내. 확인을 누르면 티켓을 다시 읽어 서버의 실제 상태를 보여 준다 */
const cancelFailureText: Record<CancelFailure, { title: string; message: string }> = {
  notCancelable: {
    title: '취소할 수 없어요',
    message: '이미 입장했거나 취소된 티켓이에요. 티켓을 다시 불러올게요.',
  },
  deadlinePassed: {
    title: '취소 마감일이 지났어요',
    message: '필요하면 주최 측에 직접 문의해 주세요.',
  },
  invalid: { title: '취소하지 못했어요', message: '티켓을 다시 불러와 상태를 확인할게요.' },
  network: {
    title: '취소됐는지 확인하지 못했어요',
    message: '티켓을 다시 불러와 상태를 확인할게요.',
  },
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
  const { lookup, cancel, pending } = useMyTicket(page.slug);
  const pinRef = useRef<HTMLInputElement>(null);
  const [phone, setPhone] = useState('');
  // 비밀번호는 이 화면 메모리에만 둔다. 티켓을 보는 동안은 취소에 다시 쓰고, 조회 화면으로 돌아오면 지운다
  const [pin, setPin] = useState('');
  const [failure, setFailure] = useState<FormFailure | null>(null);
  const [view, setView] = useState<View>({ kind: 'form' });
  const [confirmCancel, setConfirmCancel] = useState(false);
  const [cancelFailure, setCancelFailure] = useState<CancelFailure | null>(null);
  /** 방금 취소한 결과. 결과 시트를 닫으면 null */
  const [canceled, setCanceled] = useState<MyTicket | null>(null);
  /** 비밀번호를 바꾸고 돌아왔을 때 안내 (Figma 2678:34268). 다시 조회하면 지운다 */
  const [passwordChanged, setPasswordChanged] = useState(false);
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

  /** 조회·취소 실패 중 화면을 바꾸는 것. 다른 기기에서 비밀번호를 바꿨으면 조회 화면으로 돌아간다 */
  const showFailure = (kind: MyTicketFailure) => {
    if (kind === 'noRecord') setView({ kind: 'noRecord' });
    else if (kind === 'notFound') setView({ kind: 'notFound' });
    else if (kind === 'mismatch' || kind === 'locked') {
      setPin('');
      setView({ kind: 'form' });
      setFailure(kind);
    } else if (kind === 'invalid' || kind === 'network') {
      if (view.kind === 'ticket') setCancelFailure(kind);
      else setFailure(kind);
    }
  };

  const submit = async () => {
    if (mismatch) {
      retry();
      return;
    }
    setFailure(null);
    setPasswordChanged(false);
    const outcome = await lookup({ phone, password: pin });
    if (!outcome) return;
    if (outcome.ok) setView({ kind: 'ticket', ticket: outcome.ticket });
    else showFailure(outcome.failure);
  };

  const finishReset = (resetPhone: string) => {
    setPhone(resetPhone);
    setPin('');
    setFailure(null);
    setPasswordChanged(true);
    setView({ kind: 'form' });
  };

  const sendCancel = async () => {
    setConfirmCancel(false);
    const outcome = await cancel({ phone, password: pin });
    if (!outcome) return;
    if (outcome.ok) {
      setView({ kind: 'ticket', ticket: outcome.ticket });
      setCanceled(outcome.ticket);
      return;
    }
    const kind = outcome.failure;
    if (
      kind === 'notCancelable' ||
      kind === 'deadlinePassed' ||
      kind === 'invalid' ||
      kind === 'network'
    ) {
      setCancelFailure(kind);
    } else {
      showFailure(kind);
    }
  };

  // 같은 취소를 다시 보내지 않고 티켓을 다시 읽는다
  const reloadAfterCancelFailure = async () => {
    setCancelFailure(null);
    const outcome = await lookup({ phone, password: pin });
    if (!outcome) return;
    if (outcome.ok) setView({ kind: 'ticket', ticket: outcome.ticket });
    else showFailure(outcome.failure);
  };

  if (view.kind === 'notFound')
    return <PageStatus state={{ status: 'notFound' }} onRetry={leave} />;
  if (view.kind === 'ticket') {
    const { ticket } = view;
    const failureCopy = cancelFailure && cancelFailureText[cancelFailure];
    return (
      <>
        <TopBar title="내 티켓" onBack={backToForm} />
        <MyTicketView
          ticket={ticket}
          posterImageUrl={page.concert.posterImageUrl}
          cancelling={pending}
          onCancel={() => setConfirmCancel(true)}
        />
        {/* Figma 티켓취소-확인팝업 2222:139096 */}
        <Dialog
          open={confirmCancel}
          title="정말 취소하시겠습니까?"
          message="취소하면 QR을 쓸 수 없고 되돌릴 수 없어요."
          confirmLabel="취소"
          cancelLabel="아니요"
          destructive
          onConfirm={() => void sendCancel()}
          onCancel={() => setConfirmCancel(false)}
        >
          <div className={styles.cancelSummary}>
            <p className={styles.cancelSummaryTitle}>
              {`${ticket.concert.title} | ${ticket.quantity}매`}
            </p>
            <p className={styles.cancelSummaryText}>
              {`취소 마감 ${formatShortDate(ticket.cancelDeadline)} ${formatTime(ticket.cancelDeadline)}`}
            </p>
          </div>
        </Dialog>
        <Dialog
          open={failureCopy !== null}
          title={failureCopy?.title ?? ''}
          message={failureCopy?.message}
          confirmLabel="확인"
          onConfirm={() => void reloadAfterCancelFailure()}
          onCancel={() => void reloadAfterCancelFailure()}
        />
        <CancelResultSheet ticket={canceled} onClose={() => setCanceled(null)} />
      </>
    );
  }
  if (view.kind === 'reset') {
    return (
      <PasswordResetFlow
        page={page}
        initialPhone={phone}
        onBack={backToForm}
        onDone={finishReset}
      />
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
          <button
            type="button"
            className={styles.forgot}
            onClick={() => {
              setFailure(null);
              setPasswordChanged(false);
              setView({ kind: 'reset' });
            }}
          >
            비밀번호를 잊으셨나요?
          </button>
        </div>
        <div className={styles.bottom}>
          {passwordChanged && (
            <div role="status">
              <Notice type="success" icon={<img src={info} alt="" width={24} height={24} />}>
                비밀번호를 바꿨어요. 새 비밀번호로 조회해 주세요.
              </Notice>
            </div>
          )}
          <Button type="submit" disabled={!canSubmit} loading={pending}>
            {mismatch ? '다시 시도' : '내 티켓 보기'}
          </Button>
        </div>
      </form>
    </>
  );
}
