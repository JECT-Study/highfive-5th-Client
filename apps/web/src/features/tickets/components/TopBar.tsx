import back from '../assets/back24.svg';
import styles from './TopBar.module.css';

/** Figma `Top`: 뒤로 버튼 + 가운데 제목 */
export function TopBar({ title, onBack }: { title: string; onBack: () => void }) {
  return (
    <header className={styles.bar}>
      <button type="button" className={styles.back} onClick={onBack} aria-label="뒤로">
        <img src={back} alt="" width={24} height={24} />
      </button>
      <h1 className={styles.title}>{title}</h1>
    </header>
  );
}
