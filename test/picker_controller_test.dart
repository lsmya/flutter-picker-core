import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:flutter_picker_core/src/config/picker_config.dart';
import 'package:flutter_picker_core/src/controller/picker_controller.dart';
import 'package:flutter_picker_core/src/models/picker_models.dart';

void main() {
  group('PickerController', () {
    test('多选模式下达到上限后阻止继续选择', () async {
      final controller = PickerController(
        config: const PickerConfig(
          selectionConfig: PickerSelectionConfig(
            maxSelectionCount: 2,
            maxSelectionReachedMessage: '最多选择 2 项',
          ),
        ),
      );

      final first = _buildMediaItem(id: '1');
      final second = _buildMediaItem(id: '2');
      final third = _buildMediaItem(id: '3');

      await controller.onMediaTap(first);
      await controller.onMediaTap(second);
      final result = await controller.onMediaTap(third);

      expect(controller.selectedItems, <PickerMediaItem>[first, second]);
      expect(controller.selectedCount, 2);
      expect(result.completed, isFalse);
      expect(result.message, '最多选择 2 项');
    });

    test('选择拦截器阻止后不改变选择状态并返回提示', () async {
      final controller = PickerController(
        config: PickerConfig(
          selectionConfig: PickerSelectionConfig(
            selectionInterceptor: (media, context) {
              expect(media.id, 'blocked');
              expect(context.selectedItems, isEmpty);
              return const PickerInterceptResult.blocked(message: '该资源不可选');
            },
          ),
        ),
      );

      final media = _buildMediaItem(id: 'blocked');
      final result = await controller.onMediaTap(media);

      expect(controller.selectedItems, isEmpty);
      expect(result.completed, isFalse);
      expect(result.message, '该资源不可选');
    });

    test('异步拦截器放行后单选模式立即完成返回', () async {
      final controller = PickerController(
        config: PickerConfig(
          selectionConfig: PickerSelectionConfig(
            selectionMode: PickerSelectionMode.single,
            selectionInterceptor: (media, context) async {
              await Future<void>.delayed(const Duration(milliseconds: 1));
              expect(context.selectionMode, PickerSelectionMode.single);
              return const PickerInterceptResult.allowed();
            },
          ),
        ),
      );

      final media = _buildMediaItem(id: 'single');
      final result = await controller.onMediaTap(media);

      expect(result.completed, isTrue);
      expect(result.result, <PickerMediaItem>[media]);
      expect(controller.selectedItems, isEmpty);
    });
  });
}

PickerMediaItem _buildMediaItem({
  required String id,
  PickerMediaType type = PickerMediaType.image,
}) {
  return PickerMediaItem(
    id: id,
    type: type,
    title: 'asset_$id',
    duration: type == PickerMediaType.audio
        ? const Duration(milliseconds: 1200)
        : const Duration(seconds: 12),
    width: 100,
    height: 100,
    createDateTime: DateTime(2024, 1, 1),
    modifiedDateTime: DateTime(2024, 1, 2),
    assetEntity: AssetEntity(
      id: id,
      typeInt: _assetTypeFrom(type).index,
      width: 100,
      height: 100,
      title: 'asset_$id',
      duration: type == PickerMediaType.audio ? 1200 : 12,
      createDateSecond: DateTime(2024, 1, 1).millisecondsSinceEpoch ~/ 1000,
      modifiedDateSecond: DateTime(2024, 1, 2).millisecondsSinceEpoch ~/ 1000,
    ),
  );
}

AssetType _assetTypeFrom(PickerMediaType type) {
  switch (type) {
    case PickerMediaType.image:
      return AssetType.image;
    case PickerMediaType.video:
      return AssetType.video;
    case PickerMediaType.audio:
      return AssetType.audio;
  }
}
