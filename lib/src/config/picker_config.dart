import '../models/picker_models.dart';

/// 选择器总配置。
///
/// 通过分组配置的方式组织界面、选择、过滤和权限相关参数，
/// 便于接入方按需覆盖。
class PickerConfig {
  /// 创建选择器总配置。
  const PickerConfig({
    this.uiConfig = const PickerUiConfig(),
    this.selectionConfig = const PickerSelectionConfig(),
    this.filterConfig = const PickerFilterConfig(),
    this.permissionConfig = const PickerPermissionConfig(),
  });

  /// 界面样式与布局配置。
  final PickerUiConfig uiConfig;

  /// 选择行为配置。
  final PickerSelectionConfig selectionConfig;

  /// 媒体过滤与查询配置。
  final PickerFilterConfig filterConfig;

  /// 权限处理配置。
  final PickerPermissionConfig permissionConfig;
}

/// 选择器界面样式配置。
class PickerUiConfig {
  /// 创建界面样式配置。
  const PickerUiConfig({
    this.themeStyle = PickerThemeStyle.wechat,
    this.crossAxisCount = 4,
    this.gridSpacing = 2,
    this.albumPanelMaxHeight = 360,
    this.thumbnailCacheMaxEntries = 300,
    this.title = '照片和视频',
  }) : assert(crossAxisCount > 0),
       assert(gridSpacing >= 0),
       assert(albumPanelMaxHeight > 0),
       assert(thumbnailCacheMaxEntries > 0);

  /// 页面主题风格，当前仅支持微信风格。
  final PickerThemeStyle themeStyle;

  /// 网格一行显示的列数。
  final int crossAxisCount;

  /// 网格项之间的间距。
  final double gridSpacing;

  /// 相册面板最大高度。
  final double albumPanelMaxHeight;

  /// 缩略图内存缓存最大条目数。
  ///
  /// 仅在当前选择器页面生命周期内生效，页面关闭后会自动清空。
  final int thumbnailCacheMaxEntries;

  /// 页面顶部标题。
  final String title;
}

/// 选择行为配置。
///
/// 用于控制单选、多选、选择数量上限以及达到上限后的反馈策略。
class PickerSelectionConfig {
  /// 创建选择行为配置。
  const PickerSelectionConfig({
    this.selectionMode = PickerSelectionMode.multiple,
    this.maxSelectionCount = 9,
    this.maxSelectionReachedBehavior = PickerMaxSelectionReachedBehavior.mask,
    this.maxSelectionReachedMessage = '最多只能选择这么多内容',
    this.selectionInterceptor,
  }) : assert(maxSelectionCount > 0);

  /// 选择模式。
  final PickerSelectionMode selectionMode;

  /// 最大允许选择的媒体数量。
  final int maxSelectionCount;

  /// 达到最大数量时的视觉反馈策略。
  final PickerMaxSelectionReachedBehavior maxSelectionReachedBehavior;

  /// 达到最大数量时向用户展示的提示文案。
  final String maxSelectionReachedMessage;

  /// 选择拦截器。
  ///
  /// 返回阻止结果时，该媒体不会被选中。
  final PickerSelectionInterceptor? selectionInterceptor;
}

/// 媒体过滤配置。
///
/// 用于控制允许展示的媒体类型、分页数量以及内建过滤条件。
class PickerFilterConfig {
  /// 创建媒体过滤配置。
  const PickerFilterConfig({
    this.mediaTypes = const {
      PickerMediaType.image,
      PickerMediaType.video,
      PickerMediaType.audio,
    },
    this.queryInterceptor,
    this.pageSize = 60,
    this.minDuration,
    this.maxDuration,
    this.minFileSizeBytes,
    this.filterZeroDuration = true,
  }) : assert(pageSize > 0);

  /// 允许展示的媒体类型集合。
  final Set<PickerMediaType> mediaTypes;

  /// 查询拦截器。
  ///
  /// 返回 `false` 时，该媒体不会显示在列表中。
  final PickerQueryInterceptor? queryInterceptor;

  /// 每次分页期望加载的可见媒体数量。
  final int pageSize;

  /// 最小时长限制。
  final Duration? minDuration;

  /// 最大时长限制。
  final Duration? maxDuration;

  /// 最小文件大小限制，单位为字节。
  final int? minFileSizeBytes;

  /// 是否过滤时长为 0 的音视频资源。
  final bool filterZeroDuration;
}

/// 权限处理配置。
class PickerPermissionConfig {
  /// 创建权限处理配置。
  const PickerPermissionConfig({
    this.onPermissionDenied,
    this.enableOpenSettingsAction = true,
    this.enableManageLimitedAction = true,
    this.deniedTitle = '无法访问相册',
    this.deniedDescription = '请允许访问照片、视频或音频资源后再试',
  });

  /// 权限被拒绝、受限或不可访问时的回调。
  final PickerPermissionDeniedCallback? onPermissionDenied;

  /// 是否允许展示“前往设置”入口。
  final bool enableOpenSettingsAction;

  /// 是否允许在有限授权场景下展示“管理资源”入口。
  final bool enableManageLimitedAction;

  /// 权限异常态标题。
  final String deniedTitle;

  /// 权限异常态描述文案。
  final String deniedDescription;
}
