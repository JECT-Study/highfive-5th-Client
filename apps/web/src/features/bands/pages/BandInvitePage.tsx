import { generatePath, useParams } from 'react-router';
import { routes } from '../../../app/routes';
import copyIcon from '../../../shared/assets/copy16.svg';
import { useCopy } from '../../../shared/hooks/useCopy';
import { Button } from '../../../shared/ui/Button';
import leftBar from '../assets/highfive_bar_left.svg';
import rightBar from '../assets/highfive_bar_right.svg';
import mark from '../assets/highfive_h.svg';
import styles from './BandInvitePage.module.css';

export function BandInvitePage() {
  const { code } = useParams();
  // 소문자만 정규화한다. 문자를 잘라 내거나 치환하면 다른 밴드를 가리킬 수 있다.
  const inviteCode = code && /^[A-Za-z0-9]{4}$/.test(code) ? code.toUpperCase() : null;
  return (
    <main className={styles.page}>
      <title>밴드 초대 · 하이파이브</title>
      <div className={styles.mark} role="img" aria-label="하이파이브">
        <img src={leftBar} alt="" />
        <img src={mark} alt="" />
        <img src={rightBar} alt="" />
      </div>
      {inviteCode ? (
        <Invite key={inviteCode} code={inviteCode} />
      ) : (
        <header className={styles.heading}>
          <h1>초대 링크를 확인해 주세요</h1>
          <p>방 코드가 올바르지 않아요. 밴드 멤버에게 초대 링크를 다시 요청해 주세요.</p>
        </header>
      )}
    </main>
  );
}

function Invite({ code }: { code: string }) {
  const { copy, message } = useCopy();
  const appUrl = routes.appOrigin + generatePath(routes.bandInvite, { code });
  return (
    <>
      <header className={styles.heading}>
        <h1>밴드 초대가 도착했어요</h1>
        <p>하이파이브 앱에서 밴드를 확인하고 합류하세요.</p>
      </header>
      <section className={styles.codeRow} aria-label="방 코드">
        <div className={styles.code}>
          <span>방 코드</span>
          <strong>{code}</strong>
        </div>
        <Button
          size="medium"
          variant="weak"
          className={styles.copy}
          icon={<img src={copyIcon} alt="" />}
          aria-label="방 코드 복사"
          onClick={() => copy(code, '방 코드를 복사했어요.')}
        >
          복사
        </Button>
      </section>
      <a className={styles.open} href={appUrl} referrerPolicy="no-referrer">
        앱에서 열기
      </a>
      <p className={styles.feedback} role="status">
        {message}
      </p>
      <section className={styles.download}>
        <h2>아직 앱이 없으신가요?</h2>
        <p>설치한 뒤 이 초대 링크를 다시 눌러 주세요.</p>
        <div className={styles.stores}>
          <a className={styles.store} href={routes.appStore} referrerPolicy="no-referrer">
            App Store
          </a>
          <a className={styles.store} href={routes.googlePlay} referrerPolicy="no-referrer">
            Google Play
          </a>
        </div>
      </section>
    </>
  );
}
