import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_picker_core/src/ui/picker_page.dart';
import 'package:flutter_picker_core/src/view_video_page.dart';

import 'config/picker_config.dart';
import 'data/picker_data_source.dart';
import 'models/picker_models.dart';

/// 媒体选择器入口工具类。
///
/// 当前通过全屏路由打开选择器页面，并使用自定义转场实现
/// “从底部弹出”的视觉效果。
class MediaSelector {
  static Future<void> openVideo(
    BuildContext context, {
    required String? url,
    File? file,
    String? videoName,
  }) async {
    if (url == null && file == null) {
      return;
    }
    // 播放页只做展示、不返回选择结果，故泛型用 void（不可从 _showPicker 抄 List<PickerMediaItem>）
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        pageBuilder: (_, _, _) =>
            ViewVideoPage(url: url ?? '', title: videoName ?? "", file: file),
      ),
    );
  }

  /// 选择单张图片。
  static MediaSelectorSingleBuilder chooseImage() =>
      MediaSelectorSingleBuilder._(
        _MediaSelectorChainState.single(
          title: '选择图片',
          mediaTypes: const {PickerMediaType.image},
        ),
      );

  /// 选择多张图片。
  static MediaSelectorMultipleBuilder chooseImages() =>
      MediaSelectorMultipleBuilder._(
        _MediaSelectorChainState.multiple(
          title: '选择图片',
          mediaTypes: const {PickerMediaType.image},
        ),
      );

  /// 选择单个视频。
  static MediaSelectorSingleBuilder chooseVideo() =>
      MediaSelectorSingleBuilder._(
        _MediaSelectorChainState.single(
          title: '选择视频',
          mediaTypes: const {PickerMediaType.video},
        ),
      );

  /// 选择多个视频。
  static MediaSelectorMultipleBuilder chooseVideos() =>
      MediaSelectorMultipleBuilder._(
        _MediaSelectorChainState.multiple(
          title: '选择视频',
          mediaTypes: const {PickerMediaType.video},
        ),
      );

  /// 选择单个音频。
  static MediaSelectorSingleBuilder chooseAudio() =>
      MediaSelectorSingleBuilder._(
        _MediaSelectorChainState.single(
          title: '选择音频',
          mediaTypes: const {PickerMediaType.audio},
        ),
      );

  /// 选择多个音频。
  static MediaSelectorMultipleBuilder chooseAudios() =>
      MediaSelectorMultipleBuilder._(
        _MediaSelectorChainState.multiple(
          title: '选择音频',
          mediaTypes: const {PickerMediaType.audio},
        ),
      );

  /// 单选模式下选择混合媒体。
  static MediaSelectorMixedSingleBuilder chooseMedia({
    Set<PickerMediaType>? mediaTypes,
  }) => MediaSelectorMixedSingleBuilder._(
    _MediaSelectorChainState.single(
      title: '选择媒体',
      mediaTypes:
          mediaTypes ??
          const {
            PickerMediaType.image,
            PickerMediaType.video,
            PickerMediaType.audio,
          },
      allowMediaTypesOverride: true,
    ),
  );

  /// 多选模式下选择混合媒体。
  static MediaSelectorMixedMultipleBuilder chooseMultipleMedia({
    Set<PickerMediaType>? mediaTypes,
  }) => MediaSelectorMixedMultipleBuilder._(
    _MediaSelectorChainState.multiple(
      title: '选择媒体',
      mediaTypes:
          mediaTypes ??
          const {
            PickerMediaType.image,
            PickerMediaType.video,
            PickerMediaType.audio,
          },
      allowMediaTypesOverride: true,
    ),
  );

  /// 通用页面打开逻辑。
  static Future<List<PickerMediaItem>?> _showPicker(
    BuildContext context, {
    required PickerConfig config,
  }) {
    return Navigator.of(context).push<List<PickerMediaItem>>(
      PageRouteBuilder<List<PickerMediaItem>>(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 580),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => PickerPage(config: config),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          final offsetAnimation = Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curvedAnimation);
          final opacityAnimation = Tween<double>(
            begin: 0.92,
            end: 1,
          ).animate(curvedAnimation);

          return SlideTransition(
            position: offsetAnimation,
            child: FadeTransition(opacity: opacityAnimation, child: child),
          );
        },
      ),
    );
  }

  static PickerMediaItem? _toSingleResult(List<PickerMediaItem>? result) {
    if (result == null || result.isEmpty) {
      return null;
    }
    return result.first;
  }

  static PickerConfig _buildConfig(_MediaSelectorChainState state) {
    return PickerConfig(
      uiConfig: PickerUiConfig(
        title: state.title,
        crossAxisCount: state.crossAxisCount,
        gridSpacing: state.gridSpacing,
        albumPanelMaxHeight: state.albumPanelMaxHeight,
        thumbnailCacheMaxEntries: state.thumbnailCacheMaxEntries,
      ),
      selectionConfig: PickerSelectionConfig(
        selectionMode: state.selectionMode,
        maxSelectionCount: state.selectionMode == PickerSelectionMode.single
            ? 1
            : state.maxSelectionCount,
        maxSelectionReachedBehavior: state.maxSelectionReachedBehavior,
        maxSelectionReachedMessage: state.maxSelectionReachedMessage,
        selectionInterceptor: state.selectionInterceptor,
      ),
      filterConfig: PickerFilterConfig(
        mediaTypes: state.mediaTypes,
        queryInterceptor: state.queryInterceptor,
        pageSize: state.pageSize,
        minDuration: state.minDuration,
        maxDuration: state.maxDuration,
        minFileSizeBytes: state.minFileSizeBytes,
        filterZeroDuration: state.filterZeroDuration,
      ),
      permissionConfig: PickerPermissionConfig(
        onPermissionDenied: state.onPermissionDenied,
        enableOpenSettingsAction: state.enableOpenSettingsAction,
        enableManageLimitedAction: state.enableManageLimitedAction,
        deniedTitle: state.deniedTitle,
        deniedDescription: state.deniedDescription,
      ),
    );
  }
}

/// 链式调用的共享状态。
class _MediaSelectorChainState {
  const _MediaSelectorChainState({
    required this.selectionMode,
    required this.mediaTypes,
    required this.title,
    required this.crossAxisCount,
    required this.gridSpacing,
    required this.albumPanelMaxHeight,
    required this.thumbnailCacheMaxEntries,
    required this.maxSelectionCount,
    required this.maxSelectionReachedBehavior,
    required this.maxSelectionReachedMessage,
    required this.pageSize,
    required this.filterZeroDuration,
    required this.enableOpenSettingsAction,
    required this.enableManageLimitedAction,
    required this.deniedTitle,
    required this.deniedDescription,
    required this.allowMediaTypesOverride,
    this.selectionInterceptor,
    this.queryInterceptor,
    this.minDuration,
    this.maxDuration,
    this.minFileSizeBytes,
    this.onPermissionDenied,
  });

  const _MediaSelectorChainState.single({
    required String title,
    required Set<PickerMediaType> mediaTypes,
    bool allowMediaTypesOverride = false,
  }) : this(
         selectionMode: PickerSelectionMode.single,
         mediaTypes: mediaTypes,
         title: title,
         crossAxisCount: 4,
         gridSpacing: 2,
         albumPanelMaxHeight: 360,
         thumbnailCacheMaxEntries: 300,
         maxSelectionCount: 1,
         maxSelectionReachedBehavior: PickerMaxSelectionReachedBehavior.toast,
         maxSelectionReachedMessage: '最多只能选择这么多内容',
         pageSize: 60,
         filterZeroDuration: true,
         enableOpenSettingsAction: true,
         enableManageLimitedAction: true,
         deniedTitle: '无法访问相册',
         deniedDescription: '请允许访问照片、视频或音频资源后再试',
         allowMediaTypesOverride: allowMediaTypesOverride,
       );

  const _MediaSelectorChainState.multiple({
    required String title,
    required Set<PickerMediaType> mediaTypes,
    bool allowMediaTypesOverride = false,
  }) : this(
         selectionMode: PickerSelectionMode.multiple,
         mediaTypes: mediaTypes,
         title: title,
         crossAxisCount: 4,
         gridSpacing: 2,
         albumPanelMaxHeight: 360,
         thumbnailCacheMaxEntries: 300,
         maxSelectionCount: 9,
         maxSelectionReachedBehavior: PickerMaxSelectionReachedBehavior.toast,
         maxSelectionReachedMessage: '最多只能选择这么多内容',
         pageSize: 60,
         filterZeroDuration: true,
         enableOpenSettingsAction: true,
         enableManageLimitedAction: true,
         deniedTitle: '无法访问相册',
         deniedDescription: '请允许访问照片、视频或音频资源后再试',
         allowMediaTypesOverride: allowMediaTypesOverride,
       );

  final PickerSelectionMode selectionMode;
  final Set<PickerMediaType> mediaTypes;
  final String title;
  final int crossAxisCount;
  final double gridSpacing;
  final double albumPanelMaxHeight;
  final int thumbnailCacheMaxEntries;
  final int maxSelectionCount;
  final PickerMaxSelectionReachedBehavior maxSelectionReachedBehavior;
  final String maxSelectionReachedMessage;
  final PickerSelectionInterceptor? selectionInterceptor;
  final PickerQueryInterceptor? queryInterceptor;
  final int pageSize;
  final Duration? minDuration;
  final Duration? maxDuration;
  final int? minFileSizeBytes;
  final bool filterZeroDuration;
  final PickerPermissionDeniedCallback? onPermissionDenied;
  final bool enableOpenSettingsAction;
  final bool enableManageLimitedAction;
  final String deniedTitle;
  final String deniedDescription;
  final bool allowMediaTypesOverride;

  _MediaSelectorChainState copyWith({
    Set<PickerMediaType>? mediaTypes,
    String? title,
    int? crossAxisCount,
    double? gridSpacing,
    double? albumPanelMaxHeight,
    int? thumbnailCacheMaxEntries,
    int? maxSelectionCount,
    PickerMaxSelectionReachedBehavior? maxSelectionReachedBehavior,
    String? maxSelectionReachedMessage,
    PickerSelectionInterceptor? selectionInterceptor,
    bool clearSelectionInterceptor = false,
    PickerQueryInterceptor? queryInterceptor,
    bool clearQueryInterceptor = false,
    int? pageSize,
    Duration? minDuration,
    bool clearMinDuration = false,
    Duration? maxDuration,
    bool clearMaxDuration = false,
    int? minFileSizeBytes,
    bool clearMinFileSizeBytes = false,
    bool? filterZeroDuration,
    PickerPermissionDeniedCallback? onPermissionDenied,
    bool clearOnPermissionDenied = false,
    bool? enableOpenSettingsAction,
    bool? enableManageLimitedAction,
    String? deniedTitle,
    String? deniedDescription,
  }) {
    return _MediaSelectorChainState(
      selectionMode: selectionMode,
      mediaTypes: mediaTypes ?? this.mediaTypes,
      title: title ?? this.title,
      crossAxisCount: crossAxisCount ?? this.crossAxisCount,
      gridSpacing: gridSpacing ?? this.gridSpacing,
      albumPanelMaxHeight: albumPanelMaxHeight ?? this.albumPanelMaxHeight,
      thumbnailCacheMaxEntries:
          thumbnailCacheMaxEntries ?? this.thumbnailCacheMaxEntries,
      maxSelectionCount: maxSelectionCount ?? this.maxSelectionCount,
      maxSelectionReachedBehavior:
          maxSelectionReachedBehavior ?? this.maxSelectionReachedBehavior,
      maxSelectionReachedMessage:
          maxSelectionReachedMessage ?? this.maxSelectionReachedMessage,
      selectionInterceptor: clearSelectionInterceptor
          ? null
          : (selectionInterceptor ?? this.selectionInterceptor),
      queryInterceptor: clearQueryInterceptor
          ? null
          : (queryInterceptor ?? this.queryInterceptor),
      pageSize: pageSize ?? this.pageSize,
      minDuration: clearMinDuration ? null : (minDuration ?? this.minDuration),
      maxDuration: clearMaxDuration ? null : (maxDuration ?? this.maxDuration),
      minFileSizeBytes: clearMinFileSizeBytes
          ? null
          : (minFileSizeBytes ?? this.minFileSizeBytes),
      filterZeroDuration: filterZeroDuration ?? this.filterZeroDuration,
      onPermissionDenied: clearOnPermissionDenied
          ? null
          : (onPermissionDenied ?? this.onPermissionDenied),
      enableOpenSettingsAction:
          enableOpenSettingsAction ?? this.enableOpenSettingsAction,
      enableManageLimitedAction:
          enableManageLimitedAction ?? this.enableManageLimitedAction,
      deniedTitle: deniedTitle ?? this.deniedTitle,
      deniedDescription: deniedDescription ?? this.deniedDescription,
      allowMediaTypesOverride: allowMediaTypesOverride,
    );
  }
}

/// 链式 builder 的公共基类。
abstract class _MediaSelectorBuilderBase<TBuilder> {
  const _MediaSelectorBuilderBase(this.state, this._builderFactory);

  final _MediaSelectorChainState state;
  final TBuilder Function(_MediaSelectorChainState state) _builderFactory;

  TBuilder _create(_MediaSelectorChainState state) => _builderFactory(state);

  /// 配置页面标题。
  TBuilder title(String value) => _create(state.copyWith(title: value));

  /// 配置一行显示的数量。
  TBuilder crossAxisCount(int value) =>
      _create(state.copyWith(crossAxisCount: value));

  /// 配置网格间距。
  TBuilder gridSpacing(double value) =>
      _create(state.copyWith(gridSpacing: value));

  /// 配置相册面板最大高度。
  TBuilder albumPanelMaxHeight(double value) =>
      _create(state.copyWith(albumPanelMaxHeight: value));

  /// 配置缩略图内存缓存最大条目数。
  TBuilder thumbnailCacheMaxEntries(int value) =>
      _create(state.copyWith(thumbnailCacheMaxEntries: value));

  /// 配置选择拦截器。
  TBuilder selectionInterceptor(PickerSelectionInterceptor value) =>
      _create(state.copyWith(selectionInterceptor: value));

  /// 清空选择拦截器。
  TBuilder clearSelectionInterceptor() =>
      _create(state.copyWith(clearSelectionInterceptor: true));

  /// 配置查询拦截器。
  TBuilder queryInterceptor(PickerQueryInterceptor value) =>
      _create(state.copyWith(queryInterceptor: value));

  /// 清空查询拦截器。
  TBuilder clearQueryInterceptor() =>
      _create(state.copyWith(clearQueryInterceptor: true));

  /// 配置分页大小。
  TBuilder pageSize(int value) => _create(state.copyWith(pageSize: value));

  /// 配置最小时长。
  TBuilder minDuration(Duration value) =>
      _create(state.copyWith(minDuration: value));

  /// 清空最小时长。
  TBuilder clearMinDuration() =>
      _create(state.copyWith(clearMinDuration: true));

  /// 配置最大时长。
  TBuilder maxDuration(Duration value) =>
      _create(state.copyWith(maxDuration: value));

  /// 清空最大时长。
  TBuilder clearMaxDuration() =>
      _create(state.copyWith(clearMaxDuration: true));

  /// 配置最小文件大小。
  TBuilder minFileSizeBytes(int value) =>
      _create(state.copyWith(minFileSizeBytes: value));

  /// 清空最小文件大小。
  TBuilder clearMinFileSizeBytes() =>
      _create(state.copyWith(clearMinFileSizeBytes: true));

  /// 配置是否过滤 0 时长资源。
  TBuilder filterZeroDuration(bool value) =>
      _create(state.copyWith(filterZeroDuration: value));

  /// 配置权限拒绝回调。
  TBuilder onPermissionDenied(PickerPermissionDeniedCallback value) =>
      _create(state.copyWith(onPermissionDenied: value));

  /// 清空权限拒绝回调。
  TBuilder clearOnPermissionDenied() =>
      _create(state.copyWith(clearOnPermissionDenied: true));

  /// 配置是否展示前往设置。
  TBuilder enableOpenSettingsAction(bool value) =>
      _create(state.copyWith(enableOpenSettingsAction: value));

  /// 配置是否展示管理有限授权。
  TBuilder enableManageLimitedAction(bool value) =>
      _create(state.copyWith(enableManageLimitedAction: value));

  /// 配置权限异常标题。
  TBuilder deniedTitle(String value) =>
      _create(state.copyWith(deniedTitle: value));

  /// 配置权限异常描述。
  TBuilder deniedDescription(String value) =>
      _create(state.copyWith(deniedDescription: value));

  @visibleForTesting
  PickerConfig get debugConfig => MediaSelector._buildConfig(state);
}

/// 单选链式 builder 的公共基类。
abstract class _MediaSelectorSingleBuilderBase<TBuilder>
    extends _MediaSelectorBuilderBase<TBuilder> {
  const _MediaSelectorSingleBuilderBase(super.state, super.builderFactory);

  Future<PickerMediaItem?> show(BuildContext context) async {
    if (_shouldUseDeviceFilePicker(state)) {
      final items = await DeviceFilePickerService().pickFiles(
        mediaTypes: state.mediaTypes,
        allowMultiple: false,
        maxSelectionCount: 1,
      );
      return items.isEmpty ? null : items.first;
    }
    final result = await MediaSelector._showPicker(
      context,
      config: MediaSelector._buildConfig(state),
    );
    return MediaSelector._toSingleResult(result);
  }
}

/// 多选链式 builder 的公共基类。
abstract class _MediaSelectorMultipleBuilderBase<TBuilder>
    extends _MediaSelectorBuilderBase<TBuilder> {
  const _MediaSelectorMultipleBuilderBase(super.state, super.builderFactory);

  /// 配置最大选择数量。
  TBuilder maxSelectionCount(int value) =>
      _create(state.copyWith(maxSelectionCount: value));

  /// 配置达到上限后的反馈方式。
  TBuilder maxSelectionReachedBehavior(
    PickerMaxSelectionReachedBehavior value,
  ) => _create(state.copyWith(maxSelectionReachedBehavior: value));

  /// 配置达到上限后的提示文案。
  TBuilder maxSelectionReachedMessage(String value) =>
      _create(state.copyWith(maxSelectionReachedMessage: value));

  Future<List<PickerMediaItem>?> show(BuildContext context) async {
    if (_shouldUseDeviceFilePicker(state)) {
      final items = await DeviceFilePickerService().pickFiles(
        mediaTypes: state.mediaTypes,
        allowMultiple: true,
        maxSelectionCount: state.maxSelectionCount,
      );
      return items.isEmpty ? null : items;
    }
    return MediaSelector._showPicker(
      context,
      config: MediaSelector._buildConfig(state),
    );
  }
}

/// 单选链式 builder。
class MediaSelectorSingleBuilder
    extends _MediaSelectorSingleBuilderBase<MediaSelectorSingleBuilder> {
  const MediaSelectorSingleBuilder._(_MediaSelectorChainState state)
    : super(state, MediaSelectorSingleBuilder._);
}

/// 多选链式 builder。
class MediaSelectorMultipleBuilder
    extends _MediaSelectorMultipleBuilderBase<MediaSelectorMultipleBuilder> {
  const MediaSelectorMultipleBuilder._(_MediaSelectorChainState state)
    : super(state, MediaSelectorMultipleBuilder._);
}

/// 单选混合媒体链式 builder。
class MediaSelectorMixedSingleBuilder
    extends _MediaSelectorSingleBuilderBase<MediaSelectorMixedSingleBuilder> {
  const MediaSelectorMixedSingleBuilder._(_MediaSelectorChainState state)
    : super(state, MediaSelectorMixedSingleBuilder._);

  /// 配置允许展示的媒体类型。
  MediaSelectorMixedSingleBuilder mediaTypes(Set<PickerMediaType> value) {
    return _create(state.copyWith(mediaTypes: value));
  }
}

/// 多选混合媒体链式 builder。
class MediaSelectorMixedMultipleBuilder
    extends
        _MediaSelectorMultipleBuilderBase<MediaSelectorMixedMultipleBuilder> {
  const MediaSelectorMixedMultipleBuilder._(_MediaSelectorChainState state)
    : super(state, MediaSelectorMixedMultipleBuilder._);

  /// 配置允许展示的媒体类型。
  MediaSelectorMixedMultipleBuilder mediaTypes(Set<PickerMediaType> value) {
    return _create(state.copyWith(mediaTypes: value));
  }
}

/// 判断是否应跳过自定义选择器，直接打开系统文件 App 选取。
///
/// iOS 上相册中的音频资源非常有限（仅语音备忘录等），
/// 因此当业务只选择音频时，直接打开文件 App 从
/// “在我的 iPhone 上”位置选取，不再展示自定义选择器页面。
bool _shouldUseDeviceFilePicker(_MediaSelectorChainState state) {
  return Platform.isIOS &&
      state.mediaTypes.length == 1 &&
      state.mediaTypes.single == PickerMediaType.audio;
}
