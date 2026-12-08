import add from '../assets/add16.svg';
import minus from '../assets/minus16.svg';
import styles from './QuantityStepper.module.css';

/** Figma `Stepper`: 1 미만, 남은 수량 초과로는 고를 수 없다 */
export function QuantityStepper({
  value,
  max,
  onChange,
}: {
  value: number;
  max: number;
  onChange: (value: number) => void;
}) {
  return (
    <div className={styles.stepper}>
      <button
        type="button"
        className={styles.button}
        aria-label="수량 줄이기"
        disabled={value <= 1}
        onClick={() => onChange(value - 1)}
      >
        <img src={minus} alt="" width={12} height={1.33333} />
      </button>
      <output className={styles.value} aria-live="polite">
        {value}
      </output>
      <button
        type="button"
        className={styles.button}
        aria-label="수량 늘리기"
        disabled={value >= max}
        onClick={() => onChange(value + 1)}
      >
        <img src={add} alt="" width={16} height={16} />
      </button>
    </div>
  );
}
