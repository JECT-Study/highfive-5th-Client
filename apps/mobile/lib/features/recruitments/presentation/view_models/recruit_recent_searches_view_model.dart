import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 팀 모집 검색 화면의 최근 검색어 (Figma `팀모집-검색` 1946:17714). 최신이 앞.
///
/// 메모리에만 둔다. 팀 모집 탭 화면이 살아 있는 동안 유지되고, 로그아웃하면 탭과 함께 사라진다.
/// 기기에 저장하면 다른 계정으로 로그인했을 때 이전 검색어가 보이므로(로그아웃 정리 규칙) 저장하지 않는다.
final recruitRecentSearchesProvider =
    NotifierProvider.autoDispose<RecruitRecentSearchesViewModel, List<String>>(
      RecruitRecentSearchesViewModel.new,
    );

class RecruitRecentSearchesViewModel extends Notifier<List<String>> {
  /// 보여 줄 최대 개수.
  static const maxCount = 10;

  @override
  List<String> build() => const [];

  /// 검색한 말을 맨 앞에 넣는다. 같은 말은 하나만 남긴다.
  void add(String keyword) {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return;
    state = [
      trimmed,
      for (final item in state)
        if (item != trimmed) item,
    ].take(maxCount).toList();
  }

  void remove(String keyword) => state = [
    for (final item in state)
      if (item != keyword) item,
  ];

  void clear() => state = const [];
}
