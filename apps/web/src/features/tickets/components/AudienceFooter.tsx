import { operatorEmail, privacyPolicyUrl } from '../audienceLinks';
import styles from './AudienceFooter.module.css';

/** 관객 웹 하단: "운영자 문의: 이메일 | 개인정보처리방침". 처리방침은 새 창(브라우저)으로 연다 */
export function AudienceFooter() {
  return (
    <footer className={styles.footer}>
      <h2 className={styles.title}>운영자 문의</h2>
      <p className={styles.links}>
        <a className={styles.link} href={`mailto:${operatorEmail}`}>
          {operatorEmail}
        </a>
        {privacyPolicyUrl && (
          <>
            <span aria-hidden="true"> | </span>
            <a className={styles.link} href={privacyPolicyUrl} target="_blank" rel="noreferrer">
              개인정보처리방침
            </a>
          </>
        )}
      </p>
    </footer>
  );
}
