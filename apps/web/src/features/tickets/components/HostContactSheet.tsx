import { BottomSheet } from '../../../shared/ui/BottomSheet';
import { Button } from '../../../shared/ui/Button';
import { Notice } from '../../../shared/ui/Notice';
import { formatContactPhone } from '../../../shared/utils/phone';
import type { TicketPage } from '../api/ticketsApi';
import copyIcon from '../assets/copy18.svg';
import enter from '../assets/enter18.svg';
import { useCopy } from '../../../shared/hooks/useCopy';
import styles from './HostContactSheet.module.css';

function isKakaoOpenChat(link: string): boolean {
  try {
    return new URL(link).host.toLowerCase() === 'open.kakao.com';
  } catch {
    return false;
  }
}

/**
 * 비밀번호 찾기의 `주최 측에 문의하기` 시트 (Figma 2222:139048): 전화번호(복사)와 링크(열기).
 * 링크는 새 창으로 열어 카카오톡·인스타그램 앱이 있으면 그 앱이, 없으면 웹이 열린다.
 * Figma의 `주최 소음공장`은 응답에 주최 밴드가 없어 공연 이름만 보여 준다.
 */
export function HostContactSheet({
  open,
  page,
  onClose,
}: {
  open: boolean;
  page: TicketPage;
  onClose: () => void;
}) {
  const { copy, message } = useCopy();
  const phone = page.contact.phone?.trim();
  const link = page.contact.link?.trim();
  const kakao = link ? isKakaoOpenChat(link) : false;

  return (
    <BottomSheet open={open} label="주최 측에 문의하기" onClose={onClose}>
      <div className={styles.body}>
        <header className={styles.header}>
          <h2 className={styles.title}>주최 측에 문의하기</h2>
          <p className={styles.concert}>{page.concert.title}</p>
        </header>
        <section className={styles.channels}>
          {phone || link ? (
            <p className={styles.caption}>주최 측이 등록한 문의 채널</p>
          ) : (
            <p className={styles.caption}>주최 측이 등록한 문의 채널이 없어요.</p>
          )}
          {phone && (
            <div className={styles.row}>
              <span className={styles.chip}>전화번호</span>
              <span className={styles.phone}>{formatContactPhone(phone)}</span>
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
              <span className={[styles.chip, styles.square].join(' ')} aria-hidden="true">
                {kakao ? '톡' : '링크'}
              </span>
              <span className={styles.linkText}>
                <span className={styles.linkName}>{kakao ? '카카오톡 오픈채팅' : '문의 링크'}</span>
                <span className={styles.linkUrl}>{link.replace(/^https?:\/\//, '')}</span>
              </span>
              <a className={styles.action} href={link} target="_blank" rel="noreferrer">
                <span className={styles.icon}>
                  <img src={enter} alt="" />
                </span>
                열기
              </a>
            </div>
          )}
        </section>
        <Button className={styles.close} onClick={onClose}>
          닫기
        </Button>
      </div>
      {message && (
        <div className={styles.toast} role="status">
          <Notice>{message}</Notice>
        </div>
      )}
    </BottomSheet>
  );
}
