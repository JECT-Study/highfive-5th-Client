import { generatePath, Link, useNavigate, useParams } from 'react-router';
import { routes } from '../../../app/routes';
import { formatDate, formatDateTime, formatTime } from '../../../shared/utils/formatDate';
import { formatContactPhone } from '../../../shared/utils/phone';
import { Button } from '../../../shared/ui/Button';
import { SectionDivider } from '../../../shared/ui/SectionDivider';
import { Tag } from '../../../shared/ui/Tag';
import type { TicketPage, TicketPageStatus } from '../api/ticketsApi';
import { AudienceFooter } from '../components/AudienceFooter';
import { InfoSection } from '../components/InfoSection';
import { KeyValue } from '../components/KeyValue';
import { PageStatus } from '../components/PageStatus';
import { SetlistCard } from '../components/SetlistCard';
import { ConcertPageSkeleton } from '../components/TicketPageSkeleton';
import { useTicketPage } from '../hooks/useTicketPage';
import { canApply, priceLabel } from '../ticketText';
import styles from './TicketConcertPage.module.css';

// Figma 관객웹-공연페이지 2222:138765, 신청일시중지 2216:136149, 신청마감 2216:136333
const statusText: Record<
  TicketPageStatus,
  { badge: string; button: string; notice?: { title: string; description: string } }
> = {
  SELLING: { badge: '접수 중', button: '신청하기' },
  PAUSED: {
    badge: '일시중지 중',
    button: '신청 일시중지',
    notice: {
      title: '지금은 신청을 잠시 멈췄어요.',
      description: '주최 측이 다시 열면 신청할 수 있어요.',
    },
  },
  CLOSED: {
    badge: '마감됨',
    button: '신청 마감',
    notice: {
      title: '신청이 마감됐어요.',
      description: '이미 신청했다면 내 티켓에서 확인해 주세요.',
    },
  },
};

/** 관객이 신청 링크(`/t/:slug`)로 들어와 공연 정보를 보고 신청을 시작하는 페이지 (spec 35) */
export function TicketConcertPage() {
  const { slug = '' } = useParams();
  const { state, reload } = useTicketPage(slug);

  return (
    <main className={styles.page}>
      {state.status === 'ready' ? (
        <ConcertContent page={state.page} />
      ) : (
        <PageStatus state={state} onRetry={reload} skeleton={<ConcertPageSkeleton />} />
      )}
    </main>
  );
}

function ConcertContent({ page }: { page: TicketPage }) {
  const navigate = useNavigate();
  const { concert } = page;
  const place = concert.place?.trim();
  const address = concert.address?.trim();
  const region = concert.region?.trim();
  const venue = [place, region].filter(Boolean).join(' | ') || address || '장소 미정';
  const location = [place, address].filter(Boolean).join(' | ') || region || '장소 미정';
  const mapQuery = address || place;
  const teams = [...concert.teams].sort((a, b) => a.lineupOrder - b.lineupOrder);
  const text = statusText[page.status];
  const soldOut = page.status === 'SELLING' && page.remainingCount < 1;
  const myTicketPath = generatePath(routes.myTicket, { slug: page.slug });
  const schedule = `${formatDate(concert.performDate)} ${formatTime(concert.startTime)}${
    concert.endTime ? ` - ${formatTime(concert.endTime)}` : ''
  }`;

  return (
    <>
      <header className={styles.header}>
        <span className={styles.logo}>하이파이브</span>
        <Link className={styles.headerLink} to={myTicketPath}>
          티켓 조회
        </Link>
      </header>

      <div className={styles.poster}>
        {concert.posterImageUrl ? (
          <img className={styles.posterImage} src={concert.posterImageUrl} alt="공연 포스터" />
        ) : (
          <span className={styles.posterEmpty}>포스터 이미지</span>
        )}
      </div>

      <section className={styles.showInfo}>
        <Tag tagStyle={page.status === 'SELLING' ? 'filled' : 'neutral'} size="medium">
          {text.badge}
        </Tag>
        <h1 className={styles.title}>{concert.title}</h1>
        {concert.genres.length > 0 && <p className={styles.genres}>{concert.genres.join(', ')}</p>}
        <dl className={styles.rows}>
          <KeyValue label="일시">{schedule}</KeyValue>
          <KeyValue label="장소">{venue}</KeyValue>
          <KeyValue label="출연">{teams.map((team) => team.bandName).join(', ')}</KeyValue>
        </dl>
        {text.notice && (
          <div className={styles.statusNotice} role="status">
            <p className={styles.statusTitle}>{text.notice.title}</p>
            <p className={styles.statusDescription}>{text.notice.description}</p>
          </div>
        )}
      </section>

      {page.intro && (
        <>
          <SectionDivider />
          <InfoSection title="공연 소개">
            <p className={styles.body}>{page.intro}</p>
          </InfoSection>
        </>
      )}

      {page.notice && (
        <>
          <SectionDivider />
          <InfoSection title="유의 사항">
            <p className={styles.caption}>{page.notice}</p>
          </InfoSection>
        </>
      )}

      <SectionDivider />
      <InfoSection title="티켓">
        <dl className={styles.rows}>
          <KeyValue label="티켓 가격" strong>
            {priceLabel(page)}
          </KeyValue>
          {/* 별도 신청 마감 값이 없다. 서버는 공연 시작이 지나면 CLOSED로 준다 */}
          <KeyValue label="신청 마감">
            {`${formatDate(concert.performDate)} ${formatTime(concert.startTime)}`}
          </KeyValue>
        </dl>
      </InfoSection>

      <SectionDivider />
      <InfoSection title="출연 순서와 셋리스트" trailing={`${teams.length}팀`}>
        <div className={styles.setlists}>
          {teams.map((team) => (
            <SetlistCard key={team.bandId} team={team} />
          ))}
        </div>
      </InfoSection>

      <SectionDivider />
      <InfoSection title="장소">
        <p className={styles.body}>{location}</p>
        {mapQuery && (
          <a
            className={styles.map}
            href={`https://map.naver.com/p/search/${encodeURIComponent(mapQuery)}`}
            target="_blank"
            rel="noreferrer"
          >
            네이버 지도에서 보기
          </a>
        )}
      </InfoSection>

      <SectionDivider />
      <InfoSection title="예매 안내">
        <ol className={styles.guide}>
          <li>1. &apos;예매하기&apos;에서 신청하고 비밀번호 4자리를 설정해요.</li>
          <li>2. 안내된 계좌로 입금해요.(입금은 계좌이체만 지원해요.)</li>
          <li>3. 입금이 확인되면 QR이 열려요. 현장에서 보여주세요.</li>
        </ol>
      </InfoSection>

      <SectionDivider />
      <InfoSection title="취소와 환불">
        <dl className={styles.rows}>
          <KeyValue label="취소 마감일" strong>
            {formatDateTime(page.cancelDeadline)}
          </KeyValue>
          <KeyValue label="환불 규정">환불 관련 요청은 주최 측에 문의 바랍니다.</KeyValue>
        </dl>
      </InfoSection>

      {(page.contact.phone || page.contact.link) && (
        <>
          <SectionDivider />
          <InfoSection title="공연 문의">
            <dl className={[styles.rows, styles.contact].join(' ')}>
              {page.contact.phone && (
                <KeyValue label="전화" strong>
                  <a className={styles.plainLink} href={`tel:${page.contact.phone}`}>
                    {formatContactPhone(page.contact.phone)}
                  </a>
                </KeyValue>
              )}
              {page.contact.link && (
                <KeyValue
                  label={page.contact.link.includes('open.kakao.com') ? '오픈채팅' : '링크'}
                  strong
                >
                  <a
                    className={styles.underlineLink}
                    href={page.contact.link}
                    target="_blank"
                    rel="noreferrer"
                  >
                    {page.contact.link.replace(/^https?:\/\//, '')}
                  </a>
                </KeyValue>
              )}
            </dl>
          </InfoSection>
        </>
      )}

      <SectionDivider />
      <AudienceFooter />

      <div className={styles.bottom}>
        <Link className={styles.myTicketLink} to={myTicketPath}>
          이미 신청하셨나요? 내 티켓 보기 &gt;
        </Link>
        <Button
          className={styles.applyButton}
          disabled={!canApply(page)}
          onClick={() => navigate(generatePath(routes.ticketApply, { slug: page.slug }))}
        >
          {soldOut ? '남은 티켓이 없어요' : text.button}
        </Button>
      </div>
    </>
  );
}
