import { useId, useState } from 'react';
import { Chip } from '../../../shared/ui/Chip';
import { Checkbox } from '../../../shared/ui/SelectionControl';
import { TextField } from '../../../shared/ui/TextField';
import type { TicketPage } from '../api/ticketsApi';
import { allAgreed, isFree, type ApplyForm } from '../applyForm';
import { privacyConsentUrl } from '../audienceLinks';
import { consentSummary, thirdPartyDocument } from '../consentText';
import { ConsentDetailSheet } from './ConsentDetailSheet';
import stepStyles from './ApplyStep.module.css';
import styles from './ConsentStep.module.css';

/** 신청 2단계 (Figma 2614:35295): 입금자명, 초대 밴드, 필수 동의 3개 */
export function ConsentStep({
  page,
  form,
  onChange,
}: {
  page: TicketPage;
  form: ApplyForm;
  onChange: (patch: Partial<ApplyForm>) => void;
}) {
  const depositorId = useId();
  const bandHeadingId = useId();
  const [thirdPartyOpen, setThirdPartyOpen] = useState(false);
  const everyAgreed = allAgreed(form);

  return (
    <>
      {!isFree(page) && (
        <section className={[stepStyles.section, styles.depositor].join(' ')}>
          <div className={styles.depositorHeader}>
            <label className={stepStyles.heading} htmlFor={depositorId}>
              입금자명
            </label>
            <Checkbox
              checked={form.depositorSameAsName}
              onChange={(event) =>
                onChange({ depositorSameAsName: event.target.checked, depositorInput: '' })
              }
            >
              이름과 같아요
            </Checkbox>
          </div>
          {/* 체크된 채로 적기 시작하면 다른 입금자명으로 본다 */}
          <TextField
            id={depositorId}
            placeholder="이름과 다르면 적어주세요"
            value={form.depositorSameAsName ? '' : form.depositorInput}
            onChange={(event) =>
              onChange({ depositorSameAsName: false, depositorInput: event.target.value })
            }
          />
        </section>
      )}

      <section
        className={[stepStyles.section, styles.bands].join(' ')}
        aria-labelledby={bandHeadingId}
      >
        <h2 id={bandHeadingId} className={stepStyles.label}>
          어느 밴드로 초대 오셨나요?
        </h2>
        <div className={stepStyles.chips}>
          {page.invitedBands.map((band) => (
            <Chip
              key={band.bandId}
              selected={form.invitedBandId === band.bandId}
              onClick={() => onChange({ invitedBandId: band.bandId })}
            >
              {band.name}
            </Chip>
          ))}
          <Chip
            selected={form.invitedBandId === null}
            onClick={() => onChange({ invitedBandId: null })}
          >
            선택 안함
          </Chip>
        </div>

        <div className={styles.consentCard}>
          <Checkbox
            className={styles.all}
            checked={everyAgreed}
            onChange={(event) =>
              onChange({
                agreePrivacy: event.target.checked,
                agreeThirdParty: event.target.checked,
                agreeAge: event.target.checked,
              })
            }
          >
            전체 동의
          </Checkbox>
          <hr className={styles.divider} />
          <ConsentItem
            label="[필수] 개인정보 수집 및 이용 동의"
            checked={form.agreePrivacy}
            onCheck={(agreePrivacy) => onChange({ agreePrivacy })}
            summary={consentSummary.privacy}
            viewHref={privacyConsentUrl}
          />
          <ConsentItem
            label="[필수] 개인정보 제3자 제공 동의"
            checked={form.agreeThirdParty}
            onCheck={(agreeThirdParty) => onChange({ agreeThirdParty })}
            summary={consentSummary.thirdParty}
            onView={() => setThirdPartyOpen(true)}
          />
          {/* 만 18세 미만은 신청할 수 없다. 체크만 있고 전문은 없다 */}
          <ConsentItem
            label="[필수] 만 18세 이상입니다"
            checked={form.agreeAge}
            onCheck={(agreeAge) => onChange({ agreeAge })}
          />
        </div>
        <p className={styles.hint}>필수 항목에 모두 동의하면 다음으로 넘어갈 수 있어요.</p>
      </section>

      {thirdPartyOpen && (
        <ConsentDetailSheet
          document={thirdPartyDocument(page)}
          onClose={() => setThirdPartyOpen(false)}
        />
      )}
    </>
  );
}

function ConsentItem({
  label,
  checked,
  onCheck,
  summary,
  onView,
  viewHref,
}: {
  label: string;
  checked: boolean;
  onCheck: (checked: boolean) => void;
  summary?: string[];
  /** 전문을 이 화면 위 시트로 연다 */
  onView?: () => void;
  /** 전문이 있는 웹 페이지를 새 창으로 연다 */
  viewHref?: string;
}) {
  return (
    <div className={styles.item}>
      <div className={styles.itemHeader}>
        <Checkbox
          className={styles.itemLabel}
          checked={checked}
          onChange={(event) => onCheck(event.target.checked)}
        >
          {label}
        </Checkbox>
        {viewHref && (
          <a
            className={styles.view}
            href={viewHref}
            target="_blank"
            rel="noreferrer"
            aria-label={`${label} 전문 보기`}
          >
            보기
          </a>
        )}
        {onView && (
          <button
            type="button"
            className={styles.view}
            aria-label={`${label} 전문 보기`}
            onClick={onView}
          >
            보기
          </button>
        )}
      </div>
      {summary && (
        <ul className={styles.summary}>
          {summary.map((line) => (
            <li key={line}>{line}</li>
          ))}
        </ul>
      )}
    </div>
  );
}
