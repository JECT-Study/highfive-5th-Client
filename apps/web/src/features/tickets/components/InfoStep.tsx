import { useId, useState } from 'react';
import { Chip } from '../../../shared/ui/Chip';
import { TextField } from '../../../shared/ui/TextField';
import { formatPhone, isMobilePhone } from '../../../shared/utils/phone';
import type { PayType, TicketPage } from '../api/ticketsApi';
import { isFree, type ApplyForm } from '../applyForm';
import { QuantityStepper } from './QuantityStepper';
import styles from './ApplyStep.module.css';

const payTypes: { value: PayType; label: string }[] = [
  { value: 'ONLINE', label: '지금' },
  { value: 'ONSITE', label: '공연 당일 현장에서' },
];

/** 신청 1단계 (Figma 2216:136480): 수량, 이름, 연락처, 입금 시점 */
export function InfoStep({
  page,
  form,
  onChange,
}: {
  page: TicketPage;
  form: ApplyForm;
  onChange: (patch: Partial<ApplyForm>) => void;
}) {
  const nameId = useId();
  const nameErrorId = useId();
  const phoneId = useId();
  const phoneErrorId = useId();
  const payTypeId = useId();
  // 처음부터 빨간 안내를 띄우지 않고, 입력칸을 한 번 떠난 뒤에 보여준다
  const [nameTouched, setNameTouched] = useState(false);
  const [phoneTouched, setPhoneTouched] = useState(false);
  const nameMissing = nameTouched && form.name.trim() === '';
  const phoneInvalid = phoneTouched && !isMobilePhone(form.phone);

  return (
    <>
      <section className={styles.row}>
        <h2 className={styles.heading}>수량</h2>
        <QuantityStepper
          value={form.quantity}
          max={page.remainingCount}
          onChange={(quantity) => onChange({ quantity })}
        />
      </section>

      <section className={styles.section}>
        <label className={styles.label} htmlFor={nameId}>
          이름
        </label>
        <TextField
          id={nameId}
          autoComplete="name"
          placeholder="이름을 적어주세요."
          value={form.name}
          invalid={nameMissing}
          aria-describedby={nameMissing ? nameErrorId : undefined}
          onChange={(event) => onChange({ name: event.target.value })}
          onBlur={() => setNameTouched(true)}
        />
        {nameMissing && (
          <p id={nameErrorId} className={styles.error}>
            이름을 적어 주세요.
          </p>
        )}
        <label className={[styles.label, styles.spaced].join(' ')} htmlFor={phoneId}>
          연락처
        </label>
        <TextField
          id={phoneId}
          type="tel"
          inputMode="numeric"
          autoComplete="tel"
          placeholder="010-0000-0000"
          value={form.phone}
          invalid={phoneInvalid}
          aria-describedby={phoneInvalid ? phoneErrorId : undefined}
          onChange={(event) => onChange({ phone: formatPhone(event.target.value) })}
          onBlur={() => setPhoneTouched(true)}
        />
        {phoneInvalid && (
          <p id={phoneErrorId} className={styles.error}>
            휴대폰 번호 형식을 확인해 주세요.
          </p>
        )}
      </section>

      {!isFree(page) && (
        <section className={styles.section} aria-labelledby={payTypeId}>
          <h2 id={payTypeId} className={styles.heading}>
            입금은 언제할까요?
          </h2>
          <p className={styles.caption}>현장은 혼잡하니 온라인으로 결제하는 것을 추천드립니다.</p>
          <div className={styles.chips}>
            {payTypes.map((option) => (
              <Chip
                key={option.value}
                selected={form.payType === option.value}
                onClick={() => onChange({ payType: option.value })}
              >
                {option.label}
              </Chip>
            ))}
          </div>
        </section>
      )}
    </>
  );
}
