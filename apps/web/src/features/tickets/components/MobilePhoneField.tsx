import type { ComponentProps } from 'react';
import { TextField } from '../../../shared/ui/TextField';
import { formatPhone, phoneDigits } from '../../../shared/utils/phone';

type Props = Pick<
  ComponentProps<typeof TextField>,
  'id' | 'invalid' | 'disabled' | 'aria-describedby' | 'onBlur'
> & {
  value: string;
  onChange: (phone: string) => void;
};

/** 신청·조회·비밀번호 재설정에서 같은 휴대폰 입력 규칙을 사용한다. */
export function MobilePhoneField({ value, onChange, ...props }: Props) {
  return (
    <TextField
      {...props}
      type="tel"
      inputMode="numeric"
      autoComplete="tel"
      placeholder="010-0000-0000"
      value={value}
      onChange={(event) => {
        const field = event.currentTarget;
        const raw = field.value;
        const formatted = formatPhone(raw);
        if (raw !== formatted) {
          // React가 서식이 다른 값으로 입력칸을 덮으면 커서가 맨 끝으로 간다.
          // 지금 같은 값으로 맞추고 커서 앞의 숫자 개수를 보존한다.
          const before = phoneDigits(raw.slice(0, field.selectionStart ?? raw.length)).length;
          let caret = 0;
          for (let i = 0; i < before && caret < formatted.length; caret++) {
            if (formatted[caret] !== '-') i++;
          }
          if (
            formatted[caret] === '-' &&
            event.nativeEvent instanceof InputEvent &&
            event.nativeEvent.inputType === 'deleteContentForward'
          ) {
            caret++;
          }
          field.value = formatted;
          field.setSelectionRange(caret, caret);
        }
        onChange(formatted);
      }}
    />
  );
}
