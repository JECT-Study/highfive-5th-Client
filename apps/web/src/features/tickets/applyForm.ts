import { isMobilePhone } from '../../shared/utils/phone';
import type { BookingRequest, PayType, TicketPage } from './api/ticketsApi';

/** 신청 1·2단계 입력값. 화면을 떠나면 버린다 (저장소·URL에 남기지 않는다) */
export type ApplyForm = {
  quantity: number;
  name: string;
  phone: string;
  /** 아직 고르지 않았으면 null. 무료 공연은 묻지 않는다 */
  payType: PayType | null;
  /** "이름과 같아요" 체크. 체크하면 입금자명으로 이름을 보낸다 */
  depositorSameAsName: boolean;
  depositorInput: string;
  /** null = 선택 안함 */
  invitedBandId: number | null;
  agreePrivacy: boolean;
  agreeThirdParty: boolean;
  agreeAge: boolean;
};

export const initialApplyForm: ApplyForm = {
  quantity: 1,
  name: '',
  phone: '',
  payType: null,
  depositorSameAsName: true,
  depositorInput: '',
  invitedBandId: null,
  agreePrivacy: false,
  agreeThirdParty: false,
  agreeAge: false,
};

export function isFree(page: TicketPage): boolean {
  return page.free || page.price === null;
}

export function depositorName(form: ApplyForm): string {
  return (form.depositorSameAsName ? form.name : form.depositorInput).trim();
}

export function allAgreed(form: ApplyForm): boolean {
  return form.agreePrivacy && form.agreeThirdParty && form.agreeAge;
}

/** 1단계(정보 입력): 수량 1~남은 수량, 이름, 휴대폰 번호 형식, 유료면 입금 시점 */
export function isInfoStepValid(form: ApplyForm, page: TicketPage): boolean {
  return (
    form.quantity >= 1 &&
    form.quantity <= page.remainingCount &&
    form.name.trim() !== '' &&
    isMobilePhone(form.phone) &&
    (isFree(page) || form.payType !== null)
  );
}

/** 2단계(신청 정보): 유료면 입금자명, 필수 동의 3개 */
export function isConsentStepValid(form: ApplyForm, page: TicketPage): boolean {
  return (isFree(page) || depositorName(form) !== '') && allAgreed(form);
}

/** 입력이 유효한 마지막 단계까지만 들어갈 수 있다. 새로고침으로 입력을 잃으면 1단계로 돌린다 */
export function furthestStep(form: ApplyForm, page: TicketPage): 1 | 2 | 3 {
  if (!isInfoStepValid(form, page)) return 1;
  if (!isConsentStepValid(form, page)) return 2;
  return 3;
}

export function toBookingRequest(
  form: ApplyForm,
  page: TicketPage,
  password: string,
): BookingRequest {
  return {
    quantity: form.quantity,
    name: form.name.trim(),
    phone: form.phone,
    // 무료 공연은 서버가 입금 시점을 무시한다
    payType: form.payType ?? 'ONLINE',
    depositorName: isFree(page) ? form.name.trim() : depositorName(form),
    invitedBandId: form.invitedBandId,
    password,
    // 두 번 입력해 같을 때만 신청하므로 확인 값은 같다. 서버도 다시 비교한다(BOOKING_004)
    passwordConfirm: password,
    // 서버 필드는 하나라 수집·이용, 제3자 제공, 만 18세를 모두 체크했을 때만 true
    privacyAgreed: allAgreed(form),
  };
}
