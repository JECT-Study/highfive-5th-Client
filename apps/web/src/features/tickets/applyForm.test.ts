import { describe, expect, it } from 'vitest';
import { ticketPageFixture } from './api/ticketsFixtures';
import {
  furthestStep,
  initialApplyForm,
  isConsentStepValid,
  isInfoStepValid,
  toBookingRequest,
  type ApplyForm,
} from './applyForm';

const page = ticketPageFixture({ remainingCount: 3 });
const freePage = ticketPageFixture({ price: null, free: true });

const info: ApplyForm = {
  ...initialApplyForm,
  quantity: 2,
  name: ' 김민수 ',
  phone: '010-1234-5678',
  payType: 'ONSITE',
};
const agreed: ApplyForm = { ...info, agreePrivacy: true, agreeThirdParty: true, agreeAge: true };

describe('applyForm', () => {
  it('1단계는 이름·휴대폰 번호·입금 시점이 있어야 넘어간다', () => {
    expect(isInfoStepValid(info, page)).toBe(true);
    expect(isInfoStepValid({ ...info, name: '  ' }, page)).toBe(false);
    expect(isInfoStepValid({ ...info, phone: '010-1234' }, page)).toBe(false);
    expect(isInfoStepValid({ ...info, payType: null }, page)).toBe(false);
  });

  it('수량은 1 이상 남은 수량 이하만 된다', () => {
    expect(isInfoStepValid({ ...info, quantity: 0 }, page)).toBe(false);
    expect(isInfoStepValid({ ...info, quantity: 3 }, page)).toBe(true);
    expect(isInfoStepValid({ ...info, quantity: 4 }, page)).toBe(false);
  });

  it('무료 공연은 입금 시점과 입금자명을 묻지 않는다', () => {
    const free = { ...agreed, payType: null, depositorSameAsName: false, depositorInput: '' };
    expect(isInfoStepValid(free, freePage)).toBe(true);
    expect(isConsentStepValid(free, freePage)).toBe(true);
  });

  it('2단계는 필수 동의 3개를 모두 체크해야 넘어간다', () => {
    expect(isConsentStepValid(agreed, page)).toBe(true);
    expect(isConsentStepValid({ ...agreed, agreeAge: false }, page)).toBe(false);
    expect(isConsentStepValid({ ...agreed, agreeThirdParty: false }, page)).toBe(false);
  });

  it('"이름과 같아요"를 끄면 입금자명을 따로 적어야 한다', () => {
    const other = { ...agreed, depositorSameAsName: false };
    expect(isConsentStepValid(other, page)).toBe(false);
    expect(isConsentStepValid({ ...other, depositorInput: '김엄마' }, page)).toBe(true);
  });

  it('입력이 유효한 단계까지만 들어갈 수 있다', () => {
    expect(furthestStep(initialApplyForm, page)).toBe(1);
    expect(furthestStep(info, page)).toBe(2);
    expect(furthestStep(agreed, page)).toBe(3);
  });

  it('신청 본문을 만든다', () => {
    expect(toBookingRequest({ ...agreed, invitedBandId: 3 }, page, '1234')).toEqual({
      quantity: 2,
      name: '김민수',
      phone: '010-1234-5678',
      payType: 'ONSITE',
      depositorName: '김민수',
      invitedBandId: 3,
      password: '1234',
      passwordConfirm: '1234',
      privacyAgreed: true,
    });
  });

  it('무료 공연은 입금자명으로 이름을 보낸다', () => {
    const free = { ...agreed, payType: null, depositorSameAsName: false, depositorInput: '' };
    const body = toBookingRequest(free, freePage, '1234');
    expect(body.depositorName).toBe('김민수');
    expect(body.payType).toBe('ONLINE');
  });
});
