import { Notice } from '../../../shared/ui/Notice';
import { formatContactPhone } from '../../../shared/utils/phone';
import type { MyTicket } from '../api/ticketsApi';
import call from '../assets/call16.svg';
import copyIcon from '../../../shared/assets/copy16.svg';
import { useCopy } from '../../../shared/hooks/useCopy';
import styles from './ContactCard.module.css';

/** 링크 주소를 화면에 보일 때 `https://`를 뺀다 */
function linkLabel(link: string): string {
  return link.replace(/^https?:\/\//, '').replace(/\/$/, '');
}

function isKakaoOpenChat(link: string): boolean {
  try {
    return new URL(link).host.toLowerCase() === 'open.kakao.com';
  } catch {
    return false;
  }
}

/**
 * Figma `ContactCard` (2188:25065): 주최 측 전화(걸기·복사)와 링크(새 창). 환불은 앱 밖에서 주최 측과 한다.
 * 링크는 새 창으로 열어 카카오톡·인스타그램 앱이 있으면 그 앱이, 없으면 웹이 열린다.
 */
export function ContactCard({ contact }: { contact: MyTicket['contact'] }) {
  const { copy, message } = useCopy();
  const phone = contact.phone?.trim();
  const link = contact.link?.trim();
  if (!phone && !link) return null;

  return (
    <section className={styles.card} aria-label="주최 측 연락처">
      <p className={styles.title}>주최 측 연락처</p>
      {phone && (
        <div className={styles.row}>
          <span className={styles.label}>전화</span>
          <span className={styles.phone}>{formatContactPhone(phone)}</span>
          <a className={styles.action} href={`tel:${phone}`}>
            <span className={styles.icon}>
              <img src={call} alt="" />
            </span>
            전화
          </a>
          <button
            type="button"
            className={styles.action}
            onClick={() => copy(formatContactPhone(phone), '전화번호를 복사했어요.')}
          >
            <span className={styles.icon}>
              <img src={copyIcon} alt="" />
            </span>
            복사
          </button>
        </div>
      )}
      {link && (
        <div className={styles.row}>
          <span className={styles.label}>{isKakaoOpenChat(link) ? '오픈채팅' : '링크'}</span>
          <a className={styles.link} href={link} target="_blank" rel="noreferrer">
            {linkLabel(link)}
          </a>
        </div>
      )}
      <p className={styles.footnote}>주최자가 직접 입력한 연락수단이에요.</p>
      {message && (
        <div className={styles.toast} role="status">
          <Notice>{message}</Notice>
        </div>
      )}
    </section>
  );
}
