import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:flutter_picker_core/src/data/picker_data_source.dart';
import 'package:flutter_picker_core/src/models/picker_models.dart';

void main() {
  group('pickerRequestTypeFromMediaTypes', () {
    test('音频单选映射为 audio 权限类型', () {
      final result = pickerRequestTypeFromMediaTypes({PickerMediaType.audio});

      expect(result, RequestType.audio);
      expect(result.containsAudio(), isTrue);
      expect(result.containsImage(), isFalse);
      expect(result.containsVideo(), isFalse);
    });

    test('图片和音频组合映射为 image + audio', () {
      final result = pickerRequestTypeFromMediaTypes({
        PickerMediaType.image,
        PickerMediaType.audio,
      });

      expect(result.containsImage(), isTrue);
      expect(result.containsAudio(), isTrue);
      expect(result.containsVideo(), isFalse);
    });

    test('图片视频音频全量映射为 all', () {
      final result = pickerRequestTypeFromMediaTypes({
        PickerMediaType.image,
        PickerMediaType.video,
        PickerMediaType.audio,
      });

      expect(result, RequestType.all);
    });
  });
}
