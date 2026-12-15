import type { BookingResult } from './api/ticketsApi';

/**
 * 신청 완료 화면에 넘기는 값 (router location state). 새로고침해도 완료 화면이 남고, URL·저장소에는 남지 않는다.
 * 신청 응답에 공연 일시가 없어 공연 페이지에서 읽은 값을 같이 넘긴다.
 */
export type ApplyCompletion = {
  result: BookingResult;
  performDate: string;
  startTime: string;
};

export function readCompletion(state: unknown): ApplyCompletion | null {
  if (typeof state !== 'object' || state === null) return null;
  if (!('result' in state) || !('performDate' in state) || !('startTime' in state)) return null;
  const { result, performDate, startTime } = state;
  if (typeof result !== 'object' || result === null || !('summary' in result)) return null;
  if (typeof performDate !== 'string' || typeof startTime !== 'string') return null;
  return { result: result as BookingResult, performDate, startTime };
}
