import { useEffect, useState } from 'react';
import { Button } from '../../../shared/ui/Button';
import { Dialog } from '../../../shared/ui/Dialog';
import { Notice } from '../../../shared/ui/Notice';
import { TextField } from '../../../shared/ui/TextField';
import { formatPhone, isMobilePhone } from '../../../shared/utils/phone';
import type { TicketPage } from '../api/ticketsApi';
import info from '../assets/infoCircle24.svg';
import { usePasswordReset, type ResetFailure } from '../hooks/usePasswordReset';
import { HostContactSheet } from './HostContactSheet';
import { PasswordStep } from './PasswordStep';
import styles from './PasswordResetFlow.module.css';
import { TopBar } from './TopBar';

/** 인증번호 입력 제한 (spec 39 비고) */
const codeLifetime = 3 * 60 * 1000;
const codeLength = 6;

const networkText = '네트워크 상태를 확인하고 다시 시도해 주세요.';
const lockedText = '인증번호를 3번 틀려 잠시 인증할 수 없어요. 5분 뒤에 다시 시도해 주세요.';
const expiredText = '인증 시간이 지났어요. 인증번호를 다시 받아 주세요.';

/** 인증번호 받기 실패 → 번호 칸 아래 안내 */
const sendFailureText: Partial<Record<ResetFailure, string>> = {
  noRecord: '이 번호로 신청한 내역이 없어요. 번호를 다시 확인해 주세요.',
  locked: lockedText,
  tooSoon: '인증번호는 1분에 한 번 받을 수 있어요. 잠시 후 다시 받아 주세요.',
  dailyLimit: '오늘은 인증번호를 더 받을 수 없어요. 주최 측에 문의해 주세요.',
  smsFailed: '문자를 보내지 못했어요. 잠시 후 다시 시도해 주세요.',
  invalid: '휴대폰 번호를 확인해 주세요.',
};

/** 인증번호 확인 실패 → 인증번호 칸 아래 안내 */
const verifyFailureText: Partial<Record<ResetFailure, string>> = {
  wrongCode: '인증번호가 맞지 않아요. 다시 확인해 주세요.',
  expired: expiredText,
  locked: lockedText,
  invalid: '인증번호 6자리를 확인해 주세요.',
};

function remainingLabel(ms: number): string {
  const seconds = Math.ceil(ms / 1000);
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;
}

/**
 * 비밀번호 찾기 (spec 39): 신청한 번호로 문자 인증 → 새 비밀번호 4자리를 두 번 입력.
 * Figma 본인인증 2222:138963·138983, 인증번호 2222:139005, 새 비밀번호 2678:34180, 주최자 문의 2222:139048.
 * 뒤로 가면 티켓 조회 화면으로 돌아간다. 바꾸면 `onDone`으로 번호를 넘겨 조회 화면에 채운다.
 */
export function PasswordResetFlow({
  page,
  initialPhone,
  onBack,
  onDone,
}: {
  page: TicketPage;
  initialPhone: string;
  onBack: () => void;
  onDone: (phone: string) => void;
}) {
  const { sendCode, verify, changePassword, pending } = usePasswordReset(page.slug);
  const [phone, setPhone] = useState(initialPhone);
  const [code, setCode] = useState('');
  /** 인증번호를 받은 시각 + 3분. null이면 아직 받지 않았다 */
  const [deadline, setDeadline] = useState<number | null>(null);
  const [now, setNow] = useState(() => Date.now());
  const [phoneError, setPhoneError] = useState<{ text: string; field: boolean } | null>(null);
  const [codeError, setCodeError] = useState<string | null>(null);
  /** 인증에 성공하면 받는 값. 화면 메모리에만 둔다 */
  const [resetToken, setResetToken] = useState<string | null>(null);
  const [passwordAttempt, setPasswordAttempt] = useState(0);
  const [changeFailed, setChangeFailed] = useState(false);
  const [contactOpen, setContactOpen] = useState(false);

  useEffect(() => {
    if (deadline === null) return;
    const timer = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(timer);
  }, [deadline]);

  const sent = deadline !== null;
  const remaining = deadline === null ? 0 : Math.max(0, deadline - now);
  const expired = sent && remaining === 0;

  const requestCode = async () => {
    setPhoneError(null);
    setCodeError(null);
    const outcome = await sendCode(phone);
    if (!outcome) return;
    if (outcome.ok) {
      const sentAt = Date.now();
      setCode('');
      setNow(sentAt);
      setDeadline(sentAt + codeLifetime);
      return;
    }
    setPhoneError({
      text: sendFailureText[outcome.failure] ?? networkText,
      field: outcome.failure === 'noRecord' || outcome.failure === 'invalid',
    });
  };

  const confirmCode = async () => {
    setCodeError(null);
    const outcome = await verify(phone, code);
    if (!outcome) return;
    if (outcome.ok) {
      setResetToken(outcome.value);
      return;
    }
    if (outcome.failure === 'expired') setDeadline(Date.now());
    setCodeError(verifyFailureText[outcome.failure] ?? networkText);
  };

  const savePassword = async (password: string) => {
    if (!resetToken) return;
    const outcome = await changePassword(resetToken, password);
    if (!outcome) return;
    if (outcome.ok) {
      onDone(phone);
      return;
    }
    if (outcome.failure === 'tokenExpired') {
      // 인증 후 10분이 지났거나 이미 썼다. 처음부터 다시 인증한다
      setResetToken(null);
      setDeadline(null);
      setCode('');
      setPhoneError({ text: '인증 시간이 지났어요. 처음부터 다시 인증해 주세요.', field: false });
      return;
    }
    setChangeFailed(true);
  };

  const contactSheet = (
    <HostContactSheet open={contactOpen} page={page} onClose={() => setContactOpen(false)} />
  );

  if (resetToken) {
    return (
      <>
        <TopBar title="비밀번호 찾기" onBack={onBack} />
        <PasswordStep
          key={passwordAttempt}
          submitting={pending}
          onComplete={(password) => void savePassword(password)}
          title="새 비밀번호를 정해주세요"
          description="숫자 4자리예요. 바꾸면 이전 비밀번호로는 조회할 수 없어요."
          banner={
            <Notice type="success" icon={<img src={info} alt="" width={24} height={24} />}>
              본인 인증이 완료됐어요
            </Notice>
          }
        />
        <Dialog
          open={changeFailed}
          title="비밀번호를 바꾸지 못했어요"
          message="새 비밀번호를 다시 입력해 주세요."
          confirmLabel="확인"
          onConfirm={() => {
            setChangeFailed(false);
            setPasswordAttempt((n) => n + 1);
          }}
          onCancel={() => {
            setChangeFailed(false);
            setPasswordAttempt((n) => n + 1);
          }}
        />
      </>
    );
  }

  return (
    <>
      <TopBar title="비밀번호 찾기" onBack={onBack} />
      <div className={styles.content}>
        <div className={styles.intro}>
          <h2 className={styles.headline}>
            휴대폰 번호로
            <br />
            본인 인증을 해주세요
          </h2>
          {!sent && <p className={styles.sub}>신청할 때 입력한 번호로 인증번호를 보내드려요.</p>}
        </div>

        <div className={styles.field}>
          <label className={styles.label} htmlFor="reset-phone">
            휴대폰 번호
          </label>
          <div className={styles.phoneRow}>
            <TextField
              id="reset-phone"
              type="tel"
              inputMode="numeric"
              autoComplete="tel"
              placeholder="010-0000-0000"
              value={phone}
              invalid={phoneError?.field ?? false}
              disabled={sent || pending}
              onChange={(event) => {
                setPhone(formatPhone(event.target.value));
                setPhoneError(null);
              }}
            />
            <Button
              size="medium"
              variant={sent ? 'weak' : 'fill'}
              disabled={!isMobilePhone(phone) || pending}
              onClick={() => void requestCode()}
            >
              {sent ? '다시 받기' : '인증번호 받기'}
            </Button>
          </div>
          {phoneError && (
            <p className={styles.error} role="alert">
              {phoneError.text}
            </p>
          )}
        </div>

        {sent && (
          <div className={styles.field}>
            <label className={styles.label} htmlFor="reset-code">
              인증번호 6자리
            </label>
            <TextField
              id="reset-code"
              inputMode="numeric"
              autoComplete="one-time-code"
              maxLength={codeLength}
              value={code}
              invalid={codeError !== null}
              disabled={pending}
              onChange={(event) => {
                setCode(event.target.value.replace(/\D/g, '').slice(0, codeLength));
                setCodeError(null);
              }}
              suffix={
                <span
                  className={styles.timer}
                  aria-label={`남은 시간 ${remainingLabel(remaining)}`}
                >
                  {remainingLabel(remaining)}
                </span>
              }
            />
            {codeError || expired ? (
              <p className={styles.error} role="alert">
                {codeError ?? expiredText}
              </p>
            ) : (
              <p className={styles.hint}>문자로 받은 인증번호를 3분 안에 입력해 주세요.</p>
            )}
          </div>
        )}

        <div className={styles.bottom}>
          <button type="button" className={styles.contact} onClick={() => setContactOpen(true)}>
            인증이 안 되나요? 주최자에게 문의하기
          </button>
          {sent && (
            <Button
              disabled={code.length !== codeLength || expired}
              loading={pending}
              onClick={() => void confirmCode()}
            >
              확인
            </Button>
          )}
        </div>
      </div>
      {contactSheet}
    </>
  );
}
