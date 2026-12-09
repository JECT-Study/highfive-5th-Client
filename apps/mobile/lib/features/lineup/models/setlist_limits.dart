const maxSetlistSongs = 50;
const maxOriginalTitleLength = 50;
const maxOriginalArtistLength = 30;

// SetlistSongRequest의 문자 범위. 일반 기호(★, ♪, ♥ 등)는 입력할 수 있다.
final _forbiddenOriginalText = RegExp(
  r'[\r\n\u{1F000}-\u{1FAFF}\u200D\uFE0F\u20E3'
  r'\u231A-\u231B\u23E9-\u23EC\u23F0\u23F3\u25FD-\u25FE\u2614-\u2615'
  r'\u2648-\u2653\u267F\u2693\u26A1\u26AA-\u26AB\u26BD-\u26BE\u26C4-\u26C5'
  r'\u26CE\u26D4\u26EA\u26F2-\u26F3\u26F5\u26FA\u26FD\u2705\u270A-\u270B'
  r'\u2728\u274C\u274E\u2753-\u2755\u2757\u2795-\u2797\u27B0\u27BF'
  r'\u2B1B-\u2B1C\u2B50\u2B55]',
  unicode: true,
);

bool originalTitleValid(String title) =>
    title.trim().isNotEmpty &&
    title.length <= maxOriginalTitleLength &&
    !_forbiddenOriginalText.hasMatch(title);

bool originalArtistValid(String? artist) =>
    artist == null ||
    artist.length <= maxOriginalArtistLength &&
        !_forbiddenOriginalText.hasMatch(artist);
