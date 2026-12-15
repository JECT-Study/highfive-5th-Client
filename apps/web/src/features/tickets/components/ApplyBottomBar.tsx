import { Button } from '../../../shared/ui/Button';
import styles from './ApplyBottomBar.module.css';

/** Figma `BottomBar`: 예매 장수·금액 + 다음 버튼. 필수 항목을 다 채워야 버튼이 켜진다 */
export function ApplyBottomBar({
  quantity,
  total,
  canNext,
  onNext,
}: {
  quantity: number;
  total: string;
  canNext: boolean;
  onNext: () => void;
}) {
  return (
    <div className={styles.bar}>
      <div className={styles.total}>
        <span className={styles.count}>총 {quantity}장</span>
        <strong className={styles.amount}>{total}</strong>
      </div>
      <Button className={styles.next} disabled={!canNext} onClick={onNext}>
        다음
      </Button>
    </div>
  );
}
