import styles from './Skeleton.module.css';

/**
 * 내용을 불러오는 동안 자리를 잡아 두는 뼈대. 크기·모양은 쓰는 쪽이 `className`으로 정한다.
 * 읽기 도구에는 숨긴다. 불러오는 중이라는 안내는 쓰는 쪽의 `role="status"`가 맡는다.
 */
export function Skeleton({ className }: { className?: string }) {
  return <span className={[styles.bone, className].filter(Boolean).join(' ')} aria-hidden="true" />;
}
