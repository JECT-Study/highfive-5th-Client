import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/sdk/photo_picker.dart';
import '../../../uploads/data/repositories/upload_repository.dart';

final concertPosterUploadRepositoryProvider = Provider<UploadRepository>(
  (ref) => getIt<UploadRepository>(),
);

/// 명시적인 dev 예시 공연만 업로드 없이 기존 로컬 미리보기를 사용한다.
final concertPosterPreviewOnlyProvider = Provider.family<bool, int>(
  (ref, concertId) => false,
  dependencies: const [],
);

final concertPosterPickerProvider = Provider<PhotoPicker>(
  (ref) => getIt<PhotoPicker>(),
);
