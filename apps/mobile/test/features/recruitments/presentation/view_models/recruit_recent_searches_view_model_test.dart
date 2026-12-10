import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_recent_searches_view_model.dart';

void main() {
  late ProviderContainer container;
  RecruitRecentSearchesViewModel viewModel() =>
      container.read(recruitRecentSearchesProvider.notifier);
  List<String> keywords() => container.read(recruitRecentSearchesProvider);

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(recruitRecentSearchesProvider, (_, _) {});
  });

  test('최신이 앞, 같은 말은 하나만, 빈 말은 넣지 않는다', () {
    viewModel()
      ..add('소음')
      ..add(' 홍대 ')
      ..add('소음')
      ..add('  ');

    expect(keywords(), ['소음', '홍대']);
  });

  test('최대 개수까지만 남긴다', () {
    for (var i = 0; i < RecruitRecentSearchesViewModel.maxCount + 3; i++) {
      viewModel().add('검색 $i');
    }

    expect(keywords(), hasLength(RecruitRecentSearchesViewModel.maxCount));
    expect(
      keywords().first,
      '검색 ${RecruitRecentSearchesViewModel.maxCount + 2}',
    );
  });

  test('하나 지우기·전체 삭제', () {
    viewModel()
      ..add('a')
      ..add('b')
      ..remove('a');
    expect(keywords(), ['b']);

    viewModel().clear();
    expect(keywords(), isEmpty);
  });

  test('붙잡는 화면이 없으면 사라진다(로그아웃 때 탭과 함께 비워진다)', () async {
    final other = ProviderContainer();
    addTearDown(other.dispose);
    final subscription = other.listen(recruitRecentSearchesProvider, (_, _) {});
    other.read(recruitRecentSearchesProvider.notifier).add('소음');

    subscription.close();
    await Future<void>.delayed(Duration.zero);

    expect(other.read(recruitRecentSearchesProvider), isEmpty);
  });
}
