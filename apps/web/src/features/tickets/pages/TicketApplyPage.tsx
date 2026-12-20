import { useEffect, useState } from 'react';
import { generatePath, useLocation, useNavigate, useParams, useSearchParams } from 'react-router';
import { routes } from '../../../app/routes';
import { Button } from '../../../shared/ui/Button';
import { Dialog } from '../../../shared/ui/Dialog';
import type { TicketPage } from '../api/ticketsApi';
import type { ApplyCompletion } from '../applyCompletion';
import {
  furthestStep,
  initialApplyForm,
  isConsentStepValid,
  isInfoStepValid,
  toBookingRequest,
  type ApplyForm,
} from '../applyForm';
import { ApplyBottomBar } from '../components/ApplyBottomBar';
import { ConcertSummaryCard } from '../components/ConcertSummaryCard';
import { ConsentStep } from '../components/ConsentStep';
import { InfoStep } from '../components/InfoStep';
import { PageStatus } from '../components/PageStatus';
import { PasswordStep } from '../components/PasswordStep';
import { StepBar } from '../components/StepBar';
import { FormPageSkeleton } from '../components/TicketPageSkeleton';
import { TopBar } from '../components/TopBar';
import { useBookingSubmit, type BookingFailure } from '../hooks/useBookingSubmit';
import { useTicketPage } from '../hooks/useTicketPage';
import { canApply, totalLabel } from '../ticketText';
import styles from './TicketApplyPage.module.css';

type Step = 1 | 2 | 3;

const failureText: Record<
  BookingFailure,
  { title: string; message: string; confirm: string; cancel?: string }
> = {
  soldOut: {
    title: '남은 수량이 부족해요',
    message: '수량을 다시 골라 주세요.',
    confirm: '수량 다시 고르기',
  },
  unavailable: {
    title: '지금은 신청할 수 없어요',
    message: '신청이 잠시 멈췄거나 마감됐어요.',
    confirm: '공연 페이지로',
  },
  duplicate: {
    title: '이미 신청한 번호예요',
    message: '내 티켓 조회에서 신청 내역을 확인해 주세요.',
    confirm: '공연 페이지로',
  },
  invalidBand: {
    title: '초대 밴드를 다시 골라 주세요',
    message: '이 공연에 참여하지 않는 밴드예요.',
    confirm: '다시 고르기',
  },
  notFound: {
    title: '신청 페이지를 찾을 수 없어요',
    message: '링크가 바뀌었거나 없는 페이지예요.',
    confirm: '확인',
  },
  invalid: {
    title: '신청하지 못했어요',
    message: '입력한 내용을 확인하고 다시 시도해 주세요.',
    confirm: '확인',
  },
  network: {
    title: '신청하지 못했어요',
    message: '네트워크 상태를 확인하고 다시 시도해 주세요.',
    confirm: '다시 시도',
    cancel: '닫기',
  },
};

function toStep(value: string | null): Step {
  return value === '2' ? 2 : value === '3' ? 3 : 1;
}

/** 신청 3단계 (spec 35·36): 정보 입력 → 신청 정보 → 비밀번호. 단계는 `?step=`, 입력값은 이 화면 메모리에만 둔다 */
export function TicketApplyPage() {
  const { slug = '' } = useParams();
  const { state, reload, refresh } = useTicketPage(slug);

  return (
    <main className={styles.page}>
      {state.status === 'ready' ? (
        <ApplyFlow page={state.page} onRefresh={refresh} />
      ) : (
        <PageStatus state={state} onRetry={reload} skeleton={<FormPageSkeleton />} />
      )}
    </main>
  );
}

function ApplyFlow({ page, onRefresh }: { page: TicketPage; onRefresh: () => void }) {
  const navigate = useNavigate();
  const location = useLocation();
  const [searchParams, setSearchParams] = useSearchParams();
  const [draft, setDraft] = useState<ApplyForm>(initialApplyForm);
  // 다시 읽은 남은 수량보다 많이 골랐으면 남은 수량까지로 본다 (BOOKING_002 뒤)
  const form: ApplyForm = {
    ...draft,
    quantity: Math.min(draft.quantity, Math.max(page.remainingCount, 1)),
  };
  const [failure, setFailure] = useState<{ kind: BookingFailure; password: string } | null>(null);
  // 바꾸면 비밀번호 단계를 처음부터 다시 받는다
  const [passwordAttempt, setPasswordAttempt] = useState(0);
  const { submit, pending } = useBookingSubmit(page.slug);
  const concertPath = generatePath(routes.ticketPage, { slug: page.slug });

  const requested = toStep(searchParams.get('step'));
  const step = Math.min(requested, furthestStep(form, page)) as Step;

  const goToStep = (next: Step, replace = false) =>
    setSearchParams(next === 1 ? {} : { step: String(next) }, { replace });

  // 새로고침 등으로 입력을 잃은 채 뒤 단계 주소로 들어오면 입력할 수 있는 단계로 바꾼다
  useEffect(() => {
    if (step !== requested) goToStep(step, true);
  });

  const update = (patch: Partial<ApplyForm>) => setDraft((current) => ({ ...current, ...patch }));

  // 브라우저 뒤로와 같게 움직인다. 이 사이트 안의 이전 기록이 없으면(링크로 바로 들어옴) 앞 단계·공연 페이지로
  const back = () => {
    if (location.key !== 'default') navigate(-1);
    else if (step > 1) goToStep((step - 1) as Step, true);
    else navigate(concertPath, { replace: true });
  };

  const send = async (password: string) => {
    setFailure(null);
    const outcome = await submit(toBookingRequest(form, page, password));
    if (!outcome) return;
    if (outcome.ok) {
      const completion: ApplyCompletion = {
        result: outcome.result,
        performDate: page.concert.performDate,
        startTime: page.concert.startTime,
      };
      navigate(generatePath(routes.ticketComplete, { slug: page.slug }), {
        replace: true,
        state: completion,
      });
      return;
    }
    setFailure({ kind: outcome.failure, password });
  };

  const confirmFailure = () => {
    if (!failure) return;
    switch (failure.kind) {
      case 'network':
        void send(failure.password);
        return;
      case 'soldOut':
        onRefresh();
        goToStep(1, true);
        break;
      case 'invalidBand':
        onRefresh();
        update({ invitedBandId: null });
        goToStep(2, true);
        break;
      case 'invalid':
        goToStep(1, true);
        break;
      case 'unavailable':
      case 'duplicate':
      case 'notFound':
        navigate(concertPath, { replace: true });
        break;
    }
    setFailure(null);
    setPasswordAttempt((n) => n + 1);
  };

  const cancelFailure = () => {
    setFailure(null);
    setPasswordAttempt((n) => n + 1);
  };

  if (!canApply(page)) {
    return (
      <div className={styles.unavailable}>
        <h1 className={styles.unavailableTitle}>지금은 신청할 수 없어요</h1>
        <p className={styles.unavailableText}>공연 페이지에서 신청 상태를 확인해 주세요.</p>
        <Button variant="weak" size="medium" onClick={() => navigate(concertPath)}>
          공연 페이지로
        </Button>
      </div>
    );
  }

  const failureCopy = failure && failureText[failure.kind];

  return (
    <>
      <TopBar title="예매하기" onBack={back} />
      <StepBar step={step} />
      {step === 3 ? (
        <PasswordStep key={passwordAttempt} submitting={pending} onComplete={send} />
      ) : (
        <>
          <ConcertSummaryCard page={page} />
          {step === 1 ? (
            <InfoStep page={page} form={form} onChange={update} />
          ) : (
            <ConsentStep page={page} form={form} onChange={update} />
          )}
          <ApplyBottomBar
            quantity={form.quantity}
            total={totalLabel(page, form.quantity)}
            canNext={step === 1 ? isInfoStepValid(form, page) : isConsentStepValid(form, page)}
            onNext={() => goToStep((step + 1) as Step)}
          />
        </>
      )}
      <Dialog
        open={failureCopy !== null}
        title={failureCopy?.title ?? ''}
        message={failureCopy?.message}
        confirmLabel={failureCopy?.confirm ?? ''}
        cancelLabel={failureCopy?.cancel}
        onConfirm={confirmFailure}
        onCancel={failureCopy?.cancel ? cancelFailure : confirmFailure}
      />
    </>
  );
}
