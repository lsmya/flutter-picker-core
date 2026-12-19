import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../config/picker_config.dart';
import '../data/picker_data_source.dart';
import '../models/picker_models.dart';
import '../utils/video_rotation_parser.dart';

/// 一次交互后的控制器返回结果。
///
/// 用于统一表示提示文案、是否已完成选择流程以及最终结果列表。
class PickerInteractionResult {
  /// 创建交互结果。
  const PickerInteractionResult({
    this.message,
    this.completed = false,
    this.result,
  });

  /// 需要提示给用户的消息。
  final String? message;

  /// 当前交互是否已经完成整个选择流程。
  final bool completed;

  /// 完成选择流程后返回的结果列表。
  final List<PickerMediaItem>? result;
}

/// 选择器控制器。
///
/// 负责权限初始化、相册与媒体加载、已选状态维护，以及所有用户交互逻辑。
class PickerController extends ChangeNotifier {
  /// 创建控制器。
  PickerController({
    required this.config,
    PhotoManagerPermissionService? permissionService,
    PhotoManagerMediaRepository? mediaRepository,
    DeviceFilePickerService? deviceFilePickerService,
  }) : _permissionService =
           permissionService ?? PhotoManagerPermissionService(),
       _mediaRepository = mediaRepository ?? PhotoManagerMediaRepository(),
       _deviceFilePickerService =
           deviceFilePickerService ?? DeviceFilePickerService();

  /// 选择器总配置。
  final PickerConfig config;

  /// 权限服务。
  final PhotoManagerPermissionService _permissionService;

  /// 媒体仓库。
  final PhotoManagerMediaRepository _mediaRepository;

  /// 设备文件选择服务（用于 iOS 文件 App 选取）。
  final DeviceFilePickerService _deviceFilePickerService;

  /// 已选媒体映射。
  ///
  /// 使用有序 Map 保证多选序号与用户选择顺序一致。
  final LinkedHashMap<String, PickerMediaItem> _selectedMap =
      LinkedHashMap<String, PickerMediaItem>();

  /// 当前权限结果。
  PickerPermissionResult? permissionResult;

  /// 当前可切换的相册列表。
  List<PickerAlbum> albums = const [];

  /// 当前选中的相册。
  PickerAlbum? currentAlbum;

  /// 当前已加载的可见媒体列表。
  List<PickerMediaItem> items = const [];

  /// 是否处于初始化或首屏刷新状态。
  bool isInitializing = false;

  /// 是否正在加载更多分页数据。
  bool isLoadingMore = false;

  /// 相册面板是否可见。
  bool isAlbumPanelVisible = false;
  int _nextRawPage = 0;
  bool _isExhausted = false;

  /// 当前已选媒体列表。
  List<PickerMediaItem> get selectedItems => _selectedMap.values.toList();

  /// 当前已选数量。
  int get selectedCount => _selectedMap.length;

  /// 是否为多选模式。
  bool get isMultipleMode =>
      config.selectionConfig.selectionMode == PickerSelectionMode.multiple;

  /// 是否为单选模式。
  bool get isSingleMode =>
      config.selectionConfig.selectionMode == PickerSelectionMode.single;

  /// 当前是否具备访问媒体库的权限。
  bool get hasPermission => permissionResult?.isGranted ?? false;

  /// 是否存在至少一个可用相册。
  bool get hasAlbums => albums.isNotEmpty;

  /// 当前是否允许点击完成按钮。
  bool get canConfirm => isMultipleMode && selectedItems.isNotEmpty;

  /// 是否已达到最大选择数量。
  bool get maxSelectionReached =>
      isMultipleMode &&
      selectedCount >= config.selectionConfig.maxSelectionCount;

  /// 是否需要在达到上限时显示禁选蒙层。
  bool get showMaskForMaxSelection =>
      config.selectionConfig.maxSelectionReachedBehavior ==
      PickerMaxSelectionReachedBehavior.mask;

  /// 初始化控制器。
  ///
  /// 会先请求权限，再加载相册与首屏媒体数据。
  Future<void> initialize() async {
    isInitializing = true;
    notifyListeners();

    permissionResult = await _permissionService.requestPermission(
      config.permissionConfig,
      config.filterConfig.mediaTypes,
    );
    if (!hasPermission) {
      albums = const [];
      currentAlbum = null;
      items = const [];
      isInitializing = false;
      notifyListeners();
      return;
    }

    final loadedAlbums = await _mediaRepository.loadAlbums(config.filterConfig);
    if (Platform.isIOS) {
      albums = <PickerAlbum>[
        ...loadedAlbums,
        PickerAlbum.filePicker(kFilePickerAlbumName),
      ];
    } else {
      albums = loadedAlbums;
    }
    currentAlbum = loadedAlbums.isEmpty ? null : loadedAlbums.first;
    await _reloadCurrentAlbum(notifyAtStart: false);

    isInitializing = false;
    notifyListeners();
  }

  /// 调用系统文件选择器，从“在我的 iPhone 上”位置选取媒体文件。
  ///
  /// 仅在 iOS 上使用，返回的 [PickerInteractionResult] 中 [completed]
  /// 为 `true` 时表示用户已选文件，可直接关闭选择器页面。
  Future<PickerInteractionResult> pickFromDeviceFiles() async {
    final selectionConfig = config.selectionConfig;
    final allowMultiple =
        selectionConfig.selectionMode == PickerSelectionMode.multiple;
    final maxCount = allowMultiple ? selectionConfig.maxSelectionCount : 1;

    final items = await _deviceFilePickerService.pickFiles(
      mediaTypes: config.filterConfig.mediaTypes,
      allowMultiple: allowMultiple,
      maxSelectionCount: maxCount,
    );

    if (items.isEmpty) {
      return const PickerInteractionResult();
    }

    if (!allowMultiple) {
      return PickerInteractionResult(
        completed: true,
        result: await _enrichVideoOrientations(<PickerMediaItem>[items.first]),
      );
    }

    return PickerInteractionResult(
      completed: true,
      result: await _enrichVideoOrientations(items),
    );
  }

  /// 重新发起权限请求并刷新数据。
  Future<void> retryPermission() => initialize();

  /// 打开系统设置页。
  Future<void> openSettings() => _permissionService.openSettings();

  /// 在有限授权场景下打开系统资源管理页。
  Future<void> manageLimitedAccess() => _permissionService.presentLimited();

  /// 切换相册面板展开状态。
  void toggleAlbumPanel() {
    isAlbumPanelVisible = !isAlbumPanelVisible;
    notifyListeners();
  }

  /// 关闭相册面板（用于触发文件选取前清理 UI 状态）。
  void hideAlbumPanel() {
    if (isAlbumPanelVisible) {
      isAlbumPanelVisible = false;
      notifyListeners();
    }
  }

  /// 切换当前相册并重新加载列表。
  Future<void> selectAlbum(PickerAlbum album) async {
    if (currentAlbum?.id == album.id) {
      isAlbumPanelVisible = false;
      notifyListeners();
      return;
    }
    currentAlbum = album;
    isAlbumPanelVisible = false;
    notifyListeners();
    await _reloadCurrentAlbum();
  }

  /// 加载下一页媒体数据。
  Future<void> loadMore() async {
    if (isLoadingMore ||
        _isExhausted ||
        currentAlbum == null ||
        !hasPermission) {
      return;
    }
    isLoadingMore = true;
    notifyListeners();

    final pageResult = await _mediaRepository.loadPage(
      album: currentAlbum!,
      filterConfig: config.filterConfig,
      rawPage: _nextRawPage,
      visibleCount: items.length,
    );

    items = <PickerMediaItem>[...items, ...pageResult.items];
    _nextRawPage = pageResult.nextRawPage;
    _isExhausted = pageResult.isExhausted;
    isLoadingMore = false;
    notifyListeners();
  }

  /// 处理媒体点击事件。
  ///
  /// 该方法内部会依次执行：
  /// - 选择拦截器；
  /// - 单选立即返回；
  /// - 多选取消选择；
  /// - 最大数量限制判断；
  /// - 多选新增选择。
  Future<PickerInteractionResult> onMediaTap(PickerMediaItem media) async {
    final interceptor = config.selectionConfig.selectionInterceptor;
    if (interceptor != null) {
      final interceptResult = await interceptor(
        media,
        PickerSelectionContext(
          selectedItems: selectedItems,
          maxSelectionCount: config.selectionConfig.maxSelectionCount,
          selectionMode: config.selectionConfig.selectionMode,
          mediaTypes: config.filterConfig.mediaTypes,
        ),
      );
      if (!interceptResult.allowed) {
        return PickerInteractionResult(message: interceptResult.message);
      }
    }

    if (isSingleMode) {
      return PickerInteractionResult(
        completed: true,
        result: await _enrichVideoOrientations(<PickerMediaItem>[media]),
      );
    }

    if (isSelected(media)) {
      _selectedMap.remove(media.id);
      notifyListeners();
      return const PickerInteractionResult();
    }

    if (selectedCount >= config.selectionConfig.maxSelectionCount) {
      return PickerInteractionResult(
        message: config.selectionConfig.maxSelectionReachedMessage,
      );
    }

    _selectedMap[media.id] = media;
    notifyListeners();
    return const PickerInteractionResult();
  }

  /// 确认当前多选结果。
  Future<PickerInteractionResult> confirmSelection() async {
    if (!canConfirm) {
      return const PickerInteractionResult();
    }
    return PickerInteractionResult(
      completed: true,
      result: await _enrichVideoOrientations(selectedItems),
    );
  }

  /// 收口前为视频项补齐真实旋转角度。
  ///
  /// iOS 上 photo_manager 的 `orientation` 恒为 0（其宽高已是显示方向），
  /// 这里直接解析视频容器（tkhd 旋转矩阵）得到真实角度，业务侧可据此自行
  /// 换算编码帧宽高。仅解析本地已就绪的文件；iCloud 未下载或解析失败时
  /// 保持原值（相册列值或 0）。
  Future<List<PickerMediaItem>> _enrichVideoOrientations(
    List<PickerMediaItem> items,
  ) async {
    final result = <PickerMediaItem>[];
    for (final item in items) {
      result.add(await _enrichVideoOrientation(item));
    }
    return result;
  }

  Future<PickerMediaItem> _enrichVideoOrientation(PickerMediaItem item) async {
    if (!item.isVideo) {
      return item;
    }
    final asset = item.assetEntity;
    File? file;
    if (asset != null) {
      try {
        // iCloud 未下载的资产读不到数据，保持原值不阻塞确认
        if (!await asset.isLocallyAvailable(isOrigin: true)) {
          return item;
        }
        // 与上传取文件口径一致（视频走 originFile），命中同一份缓存
        file = await asset.originFile;
      } catch (_) {
        return item;
      }
    } else {
      file = item.sourceFile;
    }
    if (file == null) {
      return item;
    }
    final rotation = await VideoRotationParser.readRotationDegrees(file);
    if (rotation == null || rotation == item.orientation) {
      return item;
    }
    return item.copyWith(orientation: rotation);
  }

  /// 判断某个媒体是否已被选中。
  bool isSelected(PickerMediaItem media) => _selectedMap.containsKey(media.id);

  /// 获取某个媒体当前的选中序号。
  ///
  /// 未选中时返回 `null`。
  int? selectedIndex(PickerMediaItem media) {
    if (!isSelected(media)) {
      return null;
    }
    return _selectedMap.keys.toList().indexOf(media.id) + 1;
  }

  /// 判断某个媒体是否应在达到上限时显示禁选蒙层。
  bool isItemDisabledByMask(PickerMediaItem media) {
    return showMaskForMaxSelection && maxSelectionReached && !isSelected(media);
  }

  /// 重新加载当前相册的首屏数据。
  Future<void> _reloadCurrentAlbum({bool notifyAtStart = true}) async {
    if (notifyAtStart) {
      isInitializing = true;
      notifyListeners();
    }
    items = const [];
    _nextRawPage = 0;
    _isExhausted = false;
    if (currentAlbum != null && !currentAlbum!.isFilePicker) {
      final pageResult = await _mediaRepository.loadPage(
        album: currentAlbum!,
        filterConfig: config.filterConfig,
        rawPage: _nextRawPage,
        visibleCount: 0,
      );
      items = pageResult.items;
      _nextRawPage = pageResult.nextRawPage;
      _isExhausted = pageResult.isExhausted;
    }
    if (notifyAtStart) {
      isInitializing = false;
      notifyListeners();
    }
  }
}
