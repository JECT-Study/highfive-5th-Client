import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/sdk/photo_picker.dart';

final concertPosterPickerProvider = Provider<PhotoPicker>(
  (ref) => getIt<PhotoPicker>(),
);
