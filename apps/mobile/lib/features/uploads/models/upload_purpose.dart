/// 올리는 파일의 용도. 서버가 저장 경로를 정한다 (docs/api/profile.md 업로드 URL 발급).
enum UploadPurpose {
  /// 개인 프로필 사진
  userProfile,

  /// 밴드 대표 사진 (밴드 만들기·프로필 수정)
  bandProfile,

  /// 밴드 프로필의 사진 목록 (프로필 수정)
  bandPhoto,

  /// 공연 포스터 (공연 생성·수정)
  concertPoster,

  /// 피드 글의 사진
  feedImage,
}
