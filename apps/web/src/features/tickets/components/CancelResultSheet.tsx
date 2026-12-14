import { BottomSheet } from '../../../shared/ui/BottomSheet';
import { Button } from '../../../shared/ui/Button';
import type { MyTicket } from '../api/ticketsApi';
import check from '../assets/checkLight60.svg';
import { ContactCard } from './ContactCard';
import styles from './CancelResultSheet.module.css';

/**
 * 취소 직후 결과 시트. 환불이 필요하면 주최 측 연락처를 함께 보여 준다 (Figma 2222:139126),
 * 입금 전·무료·현장 결제는 환불할 금액이 없다고 알린다 (Figma 2222:139149). 환불은 앱 밖에서 한다.
 */
export function CancelResultSheet({
  ticket,
  onClose,
}: {
  ticket: MyTicket | null;
  onClose: () => void;
}) {
  const refund = ticket?.refund === 'IN_PROGRESS';
  const title = refund ? '티켓이 취소되었어요' : '신청이 취소되었어요';

  return (
    <BottomSheet open={ticket !== null} label={title} onClose={onClose}>
      <div className={styles.body}>
        <img className={styles.icon} src={check} alt="" width={55} height={55} />
        <h2 className={styles.title}>{title}</h2>
        <p className={styles.text}>
          {refund ? '환불은 아래 연락수단으로 주최 측에 문의해 주세요.' : '환불할 금액이 없어요.'}
        </p>
        {refund && ticket && <ContactCard contact={ticket.contact} />}
        <Button className={styles.confirm} onClick={onClose}>
          확인
        </Button>
      </div>
    </BottomSheet>
  );
}
