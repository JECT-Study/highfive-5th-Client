import { useState, type Ref } from 'react';
import styles from './PinField.module.css';

const length = 4;

/**
 * Figma `PinInput` (내티켓-조회 2222:138836): 숫자 4칸. 칸 위에 투명한 실제 입력창을 겹쳐
 * 휴대폰 숫자 키보드·붙여넣기·지우기를 그대로 쓴다. 값은 숫자만 4자리까지 받는다.
 */
export function PinField({
  label,
  value,
  onChange,
  invalid = false,
  disabled = false,
  inputRef,
}: {
  label: string;
  value: string;
  onChange: (value: string) => void;
  invalid?: boolean;
  disabled?: boolean;
  inputRef?: Ref<HTMLInputElement>;
}) {
  const [focused, setFocused] = useState(false);

  return (
    <div className={styles.field}>
      <div className={styles.boxes} aria-hidden="true">
        {Array.from({ length }, (_, index) => (
          <span
            key={index}
            className={[
              styles.box,
              invalid && styles.error,
              !invalid && focused && index === Math.min(value.length, length - 1) && styles.active,
            ]
              .filter(Boolean)
              .join(' ')}
          >
            {index < value.length && <span className={styles.dot} />}
          </span>
        ))}
      </div>
      <input
        ref={inputRef}
        className={styles.input}
        aria-label={label}
        aria-invalid={invalid || undefined}
        inputMode="numeric"
        autoComplete="off"
        maxLength={length}
        value={value}
        disabled={disabled}
        onFocus={() => setFocused(true)}
        onBlur={() => setFocused(false)}
        onChange={(event) => onChange(event.target.value.replace(/\D/g, '').slice(0, length))}
      />
    </div>
  );
}
