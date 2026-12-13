import { useId, useState } from 'react';
import type { LineupTeam } from '../api/ticketsApi';
import chevron from '../assets/chevron16.svg';
import styles from './SetlistCard.module.css';

/** Figma `SetlistCard`: 출연 순서 + 밴드 이름, 셋리스트는 눌러서 펼친다 */
export function SetlistCard({ team }: { team: LineupTeam }) {
  const [open, setOpen] = useState(false);
  const listId = useId();
  const songCount = team.setlist.length;

  return (
    <div className={styles.card}>
      <div className={styles.row}>
        <span className={styles.order}>{team.lineupOrder}</span>
        <span className={styles.avatar} aria-hidden="true" />
        <span className={styles.name}>{team.bandName}</span>
        {songCount === 0 ? (
          <span className={styles.empty}>셋리스트 미등록</span>
        ) : (
          <button
            type="button"
            className={styles.toggle}
            aria-expanded={open}
            aria-controls={listId}
            onClick={() => setOpen((value) => !value)}
          >
            {open ? '셋리스트 접기' : `셋리스트 ${songCount}곡`}
            <img
              className={[styles.chevron, open && styles.chevronOpen].filter(Boolean).join(' ')}
              src={chevron}
              alt=""
              width={16}
              height={16}
            />
          </button>
        )}
      </div>
      {open && (
        <ol id={listId} className={styles.songs}>
          {team.setlist.map((song, index) => (
            <li key={song.trackId} className={styles.song}>
              <span>{index + 1}</span>
              <span>{song.artist ? `${song.songTitle} | ${song.artist}` : song.songTitle}</span>
            </li>
          ))}
        </ol>
      )}
    </div>
  );
}
