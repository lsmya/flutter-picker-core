library;

/// 对外导出媒体选择器入口。
export 'src/media_selector.dart'
    show
        MediaSelector,
        MediaSelectorSingleBuilder,
        MediaSelectorMultipleBuilder,
        MediaSelectorMixedSingleBuilder,
        MediaSelectorMixedMultipleBuilder;

/// 对外导出可选的高级配置对象。
export 'src/config/picker_config.dart'
    show
        PickerConfig,
        PickerUiConfig,
        PickerSelectionConfig,
        PickerFilterConfig,
        PickerPermissionConfig;

/// 对外导出快捷 API 需要使用的模型与类型。
export 'src/models/picker_models.dart'
    show
        PickerThemeStyle,
        PickerSelectionMode,
        PickerMaxSelectionReachedBehavior,
        PickerMediaType,
        PickerPermissionState,
        PickerSelectionInterceptor,
        PickerQueryInterceptor,
        PickerPermissionDeniedCallback,
        PickerInterceptResult,
        PickerMediaItem,
        PickerSelectionContext,
        PickerQueryContext;

/// 对外导出缩略图尺寸类型（配合 PickerMediaItem.thumbnailData 使用）。
export 'package:photo_manager/photo_manager.dart' show ThumbnailSize;

/// 对外导出折叠屏形态识别工具（iPhone Duo 等）。
export 'src/utils/foldable_helper.dart' show FoldableHelper;
