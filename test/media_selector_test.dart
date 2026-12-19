import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_picker_core/src/media_selector.dart';
import 'package:flutter_picker_core/src/models/picker_models.dart';

void main() {
  group('MediaSelector chain builders', () {
    test('chooseImage 链式配置后仍保持单选图片语义', () {
      final config = MediaSelector.chooseImage()
          .title('选择头像')
          .crossAxisCount(3)
          .pageSize(24)
          .debugConfig;

      expect(config.uiConfig.title, '选择头像');
      expect(config.uiConfig.crossAxisCount, 3);
      expect(config.filterConfig.pageSize, 24);
      expect(config.selectionConfig.selectionMode, PickerSelectionMode.single);
      expect(config.selectionConfig.maxSelectionCount, 1);
      expect(config.filterConfig.mediaTypes, {PickerMediaType.image});
    });

    test('chooseImages 链式配置后会保留多选相关策略', () {
      final config = MediaSelector.chooseImages()
          .title('选择图片')
          .maxSelectionCount(5)
          .maxSelectionReachedBehavior(PickerMaxSelectionReachedBehavior.mask)
          .maxSelectionReachedMessage('最多 5 张')
          .debugConfig;

      expect(
        config.selectionConfig.selectionMode,
        PickerSelectionMode.multiple,
      );
      expect(config.selectionConfig.maxSelectionCount, 5);
      expect(
        config.selectionConfig.maxSelectionReachedBehavior,
        PickerMaxSelectionReachedBehavior.mask,
      );
      expect(config.selectionConfig.maxSelectionReachedMessage, '最多 5 张');
      expect(config.filterConfig.mediaTypes, {PickerMediaType.image});
    });

    test('chooseMultipleMedia 链式配置后会保留过滤与权限参数', () {
      Future<bool> queryInterceptor(
        PickerMediaItem media,
        PickerQueryContext context,
      ) async => !media.isAudio;

      Future<void> onPermissionDenied(PickerPermissionState state) async {}

      final config = MediaSelector.chooseMultipleMedia()
          .title('选择素材')
          .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
          .pageSize(30)
          .minFileSizeBytes(1024)
          .queryInterceptor(queryInterceptor)
          .onPermissionDenied(onPermissionDenied)
          .deniedTitle('权限不足')
          .debugConfig;

      expect(
        config.selectionConfig.selectionMode,
        PickerSelectionMode.multiple,
      );
      expect(config.filterConfig.mediaTypes, {
        PickerMediaType.image,
        PickerMediaType.video,
      });
      expect(config.filterConfig.pageSize, 30);
      expect(config.filterConfig.minFileSizeBytes, 1024);
      expect(config.filterConfig.queryInterceptor, same(queryInterceptor));
      expect(
        config.permissionConfig.onPermissionDenied,
        same(onPermissionDenied),
      );
      expect(config.permissionConfig.deniedTitle, '权限不足');
    });
  });
}
