import styles from './StepBar.module.css';

const labels = ['정보 입력', '신청 정보', '비밀번호'];

/** Figma `Stepbar`: 신청 3단계 이름과 진행 막대. `step`은 1부터 */
export function StepBar({ step }: { step: 1 | 2 | 3 }) {
  return (
    <div className={styles.stepBar}>
      <ol className={styles.labels}>
        {labels.map((label, index) => (
          <li
            key={label}
            className={index + 1 === step ? styles.current : styles.label}
            aria-current={index + 1 === step ? 'step' : undefined}
          >
            {label}
          </li>
        ))}
      </ol>
      <div className={styles.track} aria-hidden="true">
        <div className={styles.fill} style={{ width: `${(step / labels.length) * 100}%` }} />
      </div>
    </div>
  );
}
