/// 사진 선택기에서 받은 파일의 실제 바이트 수와 MIME을 업로드 전에 확인한다.
enum ConcertPosterIssue { empty, tooLarge, unsupported }

ConcertPosterIssue? validateConcertPoster(int sizeBytes, String? contentType) {
  if (sizeBytes <= 0) return ConcertPosterIssue.empty;
  if (sizeBytes > 10 * 1024 * 1024) return ConcertPosterIssue.tooLarge;
  if (contentType != 'image/jpeg' &&
      contentType != 'image/png' &&
      contentType != 'image/heic') {
    return ConcertPosterIssue.unsupported;
  }
  return null;
}
