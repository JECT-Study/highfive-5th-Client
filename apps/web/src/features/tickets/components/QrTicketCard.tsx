import { useRef, useState, type PointerEvent } from 'react';
import { Button } from '../../../shared/ui/Button';
import { formatMonthDayTime } from '../../../shared/utils/formatDate';
import type { TicketQr } from '../api/ticketsApi';
import arrow from '../assets/arrowLeft24.svg';
import arrowDim from '../assets/arrowLeftDim16.svg';
import { qrPath, saveQrImage } from '../qrCode';
import styles from './QrTicketCard.module.css';

/** 손가락을 이만큼 밀면 다음·이전 QR로 넘긴다 */
const swipeDistance = 40;

function NavButton({
  direction,
  enabled,
  onClick,
}: {
  direction: 'prev' | 'next';
  enabled: boolean;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      className={[styles.nav, direction === 'next' && styles.next].filter(Boolean).join(' ')}
      aria-label={direction === 'prev' ? '이전 티켓' : '다음 티켓'}
      disabled={!enabled}
      onClick={onClick}
    >
      {enabled ? (
        <img src={arrow} alt="" width={24} height={24} />
      ) : (
        <img src={arrowDim} alt="" width={16} height={16} />
      )}
    </button>
  );
}

/**
 * Figma `QRTicket` (2188:25010): 1매당 QR 1개를 옆으로 넘겨 보여 준다.
 * 입장한 티켓은 QR을 흐리게 하고 입장 시각을 보여 준다 (일부 입장 2222:138931, 모두 입장 2222:138948).
 */
export function QrTicketCard({
  tickets,
  concertTitle,
}: {
  tickets: TicketQr[];
  concertTitle: string;
}) {
  const [index, setIndex] = useState(0);
  const [saveFailed, setSaveFailed] = useState(false);
  const swipeStart = useRef<number | null>(null);
  const total = tickets.length;
  const current = tickets[Math.min(index, total - 1)];
  const number = index + 1;
  const allEntered = tickets.every((ticket) => ticket.entered);
  const { size, path } = qrPath(current.qrToken);

  const move = (next: number) => {
    if (next < 0 || next >= total) return;
    setIndex(next);
    setSaveFailed(false);
  };

  const onPointerUp = (event: PointerEvent) => {
    if (swipeStart.current === null) return;
    const distance = event.clientX - swipeStart.current;
    swipeStart.current = null;
    if (distance <= -swipeDistance) move(index + 1);
    else if (distance >= swipeDistance) move(index - 1);
  };

  const save = async () => {
    try {
      await saveQrImage(current.qrToken, `${concertTitle} 티켓 ${number}.png`);
      setSaveFailed(false);
    } catch {
      setSaveFailed(true);
    }
  };

  return (
    <section className={styles.card} aria-label={`티켓 ${number} / ${total}`}>
      <div className={styles.top}>
        <span className={styles.tag}>{current.entered ? '입장 완료' : '입장 가능'}</span>
        <p className={styles.count}>{`티켓 ${number} / ${total}`}</p>
      </div>

      <div
        className={styles.row}
        onPointerDown={(event) => {
          swipeStart.current = event.clientX;
        }}
        onPointerUp={onPointerUp}
        onPointerCancel={() => {
          swipeStart.current = null;
        }}
      >
        {total > 1 && (
          <NavButton direction="prev" enabled={index > 0} onClick={() => move(index - 1)} />
        )}
        <div className={styles.qrBox}>
          <svg
            className={[styles.qr, current.entered && styles.entered].filter(Boolean).join(' ')}
            viewBox={`0 0 ${size} ${size}`}
            shapeRendering="crispEdges"
            role="img"
            aria-label={current.entered ? `티켓 ${number} 입장 완료 QR` : `티켓 ${number} 입장 QR`}
          >
            <path d={path} />
          </svg>
          {current.entered && <p className={styles.enteredLabel}>입장 완료</p>}
        </div>
        {total > 1 && (
          <NavButton direction="next" enabled={index < total - 1} onClick={() => move(index + 1)} />
        )}
      </div>

      {total > 1 && (
        <div className={styles.pager} aria-hidden="true">
          {tickets.map((ticket, dot) => (
            <span
              key={ticket.qrToken}
              className={[styles.dot, dot === index && styles.dotActive].filter(Boolean).join(' ')}
            />
          ))}
        </div>
      )}

      {current.entered ? (
        <>
          <div className={styles.text}>
            <p className={styles.title}>{`${number}번 티켓은 입장했어요`}</p>
            {current.enteredAt && (
              <p className={styles.sub}>{`${formatMonthDayTime(current.enteredAt)} 입장`}</p>
            )}
          </div>
          {allEntered ? (
            <p className={styles.footer}>{`${total}매 모두 입장했어요`}</p>
          ) : (
            total > 1 && <p className={styles.footer}>일행은 옆으로 넘겨 다음 QR을 보여주세요</p>
          )}
        </>
      ) : (
        <>
          <div className={styles.text}>
            <p className={styles.title}>입장할 때 이 QR을 보여주세요</p>
            <p className={styles.sub}>
              {total > 1
                ? 'QR 1개로 1명이 입장해요. 일행은 옆으로 넘겨 주세요.'
                : 'QR 1개로 1명이 입장해요.'}
            </p>
          </div>
          <Button variant="weak" size="small" onClick={() => void save()}>
            이미지 저장
          </Button>
          {saveFailed && (
            <p className={styles.error} role="alert">
              이미지를 저장하지 못했어요. 화면을 캡처해 주세요.
            </p>
          )}
        </>
      )}
    </section>
  );
}
