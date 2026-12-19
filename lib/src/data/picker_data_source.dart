import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:photo_manager/photo_manager.dart';

import '../config/picker_config.dart';
import '../models/picker_models.dart';

/// iOS 上虚拟”从我的 iPhone 中选择”相册的展示名称。
const String kFilePickerAlbumName = '从我的 iPhone 中选择';

/// 已知系统相册英文名到中文名的映射。
///
/// Android `BUCKET_DISPLAY_NAME` 和 iOS 相册名称在系统语言为中文时
/// 可能仍返回英文，此处做兜底映射。
const Map<String, String> _albumNameLocalizationMap = {
  'Recent': '最近项目',
  'Camera': '相机',
  'Screenshots': '截图',
  'Download': '下载',
  'Downloads': '下载',
  'Pictures': '图片',
  'Movies': '视频',
  'Video': '视频',
  'Videos': '视频',
  'Movies & TV': '影视',
  'Recordings': '录音',
  'Music': '音乐',
  'Ringtones': '铃声',
  'Alarms': '闹钟',
  'Notifications': '通知',
  'DCIM': '相机',
  'WhatsApp': 'WhatsApp',
  'WhatsApp Images': 'WhatsApp 图片',
  'WhatsApp Video': 'WhatsApp 视频',
  'Telegram': 'Telegram',
  'Telegram Images': 'Telegram 图片',
  'Telegram Video': 'Telegram 视频',
  'WeChat': '微信',
  'WeChat Images': '微信图片',
  'WeChat Video': '微信视频',
  'Tencent': '腾讯',
  'QQ': 'QQ',
  'QQ Images': 'QQ 图片',
  'QQ Video': 'QQ 视频',
  'Sinaweibo': '新浪微博',
  'Instagram': 'Instagram',
  'TikTok': '抖音',
  'Kuaishou': '快手',
  'Snapchat': 'Snapchat',
  'Facebook': 'Facebook',
  'Twitter': 'Twitter',
  'GIF': 'GIF',
  'Live Photos': '实况照片',
  'Favorites': '个人收藏',
  'Selfies': '自拍',
  'Panoramas': '全景照片',
  'Portrait': '人像',
  'Slo-mo': '慢动作',
  'Time-lapse': '延时摄影',
  'Bursts': '连拍',
  'Screen Recordings': '屏幕录制',
  'Depth Effect': '人像',
  'Animated': '动图',
  'RAW': 'RAW',
  'Imports': '导入',
  'Hidden': '已隐藏',
  'Recently Added': '最新添加',
  'Recently Deleted': '最近删除',
  'iCloud Photos': 'iCloud 照片',
  'My Photo Stream': '我的照片流',
};

/// 将相册原始名称本地化为中文显示名。
///
/// 优先匹配 `isAll` 标记的"全部"相册；
/// 其次在映射表中做大小写不敏感查找；
/// 未命中时返回原始名称。
String localizeAlbumName(String name, {bool isAll = false}) {
  if (isAll) {
    return '最近项目';
  }
  final lower = name.toLowerCase();
  for (final entry in _albumNameLocalizationMap.entries) {
    if (entry.key.toLowerCase() == lower) {
      return entry.value;
    }
  }
  return name;
}

/// 将媒体类型集合映射为 `photo_manager` 的请求类型。
///
/// 该映射同时用于：
/// - Android 权限动态申请；
/// - 相册与资源列表读取。
RequestType pickerRequestTypeFromMediaTypes(Set<PickerMediaType> mediaTypes) {
  if (mediaTypes.isEmpty) {
    return RequestType.common;
  }

  final requestTypes = <RequestType>[];
  for (final mediaType in mediaTypes) {
    switch (mediaType) {
      case PickerMediaType.image:
        requestTypes.add(RequestType.image);
      case PickerMediaType.video:
        requestTypes.add(RequestType.video);
      case PickerMediaType.audio:
        requestTypes.add(RequestType.audio);
    }
  }

  return RequestType.fromTypes(requestTypes);
}

/// 权限请求结果。
class PickerPermissionResult {
  /// 创建权限结果。
  const PickerPermissionResult({
    required this.state,
    required this.canOpenSettings,
    required this.canManageLimited,
  });

  /// 当前权限状态。
  final PickerPermissionState state;

  /// 是否允许前往系统设置。
  final bool canOpenSettings;

  /// 是否允许管理有限授权资源。
  final bool canManageLimited;

  /// 当前是否已具备可访问媒体资源的权限。
  bool get isGranted =>
      state == PickerPermissionState.authorized ||
      state == PickerPermissionState.limited;
}

/// 相册模型。
class PickerAlbum {
  /// 创建相册模型。
  const PickerAlbum({
    required this.id,
    required this.name,
    required this.count,
    this.entity,
    this.cover,
    this.isFilePicker = false,
  });

  /// 创建用于触发 iOS 文件 App 选取的虚拟相册。
  const PickerAlbum.filePicker(String name)
    : this(
        id: _filePickerAlbumId,
        name: name,
        count: 0,
        entity: null,
        cover: null,
        isFilePicker: true,
      );

  /// 虚拟“从我的 iPhone 中选择”相册的唯一标识。
  static const String _filePickerAlbumId = '__picker_core_file_picker__';

  /// 相册唯一标识。
  final String id;

  /// 相册名称。
  final String name;

  /// 相册内资源数量。
  final int count;

  /// 底层相册实体。
  ///
  /// 当 [isFilePicker] 为 `true` 时为 `null`。
  final AssetPathEntity? entity;

  /// 相册封面资源。
  final AssetEntity? cover;

  /// 是否为触发文件系统选取的虚拟相册。
  ///
  /// 在 iOS 上用于展示“从我的 iPhone 中选择”入口，
  /// 点击后调用系统文件选择器而非读取相册资源。
  final bool isFilePicker;
}

/// 单次分页加载结果。
class PickerPageResult {
  /// 创建分页结果。
  const PickerPageResult({
    required this.items,
    required this.nextRawPage,
    required this.isExhausted,
  });

  /// 当前分页经过过滤后得到的可见媒体。
  final List<PickerMediaItem> items;

  /// 下一次继续读取时应使用的原始页码。
  final int nextRawPage;

  /// 数据源是否已经读尽。
  final bool isExhausted;
}

/// 基于 `photo_manager` 的权限服务。
class PhotoManagerPermissionService {
  /// 请求媒体访问权限。
  Future<PickerPermissionResult> requestPermission(
    PickerPermissionConfig config,
    Set<PickerMediaType> mediaTypes,
  ) async {
    final needsGalleryPermission =
        Platform.isAndroid ||
        Platform.isIOS ||
        Platform.operatingSystem == 'ohos';
    if (!needsGalleryPermission) {
      return const PickerPermissionResult(
        state: PickerPermissionState.authorized,
        canOpenSettings: false,
        canManageLimited: false,
      );
    }
    final requestOption = PermissionRequestOption(
      androidPermission: AndroidPermission(
        type: pickerRequestTypeFromMediaTypes(mediaTypes),
        mediaLocation: false,
      ),
      ohosPermissions: const <String>['ohos.permission.READ_IMAGEVIDEO'],
    );
    // Android 14+ 部分授权下 photo_manager 会短路后续权限请求：
    // 只要 READ_MEDIA_VISUAL_USER_SELECTED 已授权，切换图片/视频时不会再弹系统授权框，
    // 导致只能看到之前勾选的资源。这里每次选择前先检查状态，处于有限授权时主动拉起
    // 系统授权界面，让用户重新选择资源或改为允许全部。
    if (Platform.isAndroid) {
      final currentPermission = await PhotoManager.getPermissionState(
        requestOption: requestOption,
      );
      if (currentPermission.isLimited) {
        await PhotoManager.presentLimited(
          type: pickerRequestTypeFromMediaTypes(mediaTypes),
        );
      }
    }
    final permission = await PhotoManager.requestPermissionExtend(
      requestOption: requestOption,
    );
    final state = _mapPermissionState(permission);
    if (state == PickerPermissionState.denied ||
        state == PickerPermissionState.restricted) {
      await config.onPermissionDenied?.call(state);
    }
    return PickerPermissionResult(
      state: state,
      canOpenSettings: config.enableOpenSettingsAction,
      canManageLimited:
          config.enableManageLimitedAction &&
          state == PickerPermissionState.limited,
    );
  }

  /// 打开系统设置。
  Future<void> openSettings() => PhotoManager.openSetting();

  /// 打开有限授权资源管理界面。
  Future<void> presentLimited() => PhotoManager.presentLimited();

  /// 将 `photo_manager` 的权限状态映射为组件内部状态。
  PickerPermissionState _mapPermissionState(PermissionState state) {
    if (state.isAuth) {
      return PickerPermissionState.authorized;
    }
    if (state.isLimited) {
      return PickerPermissionState.limited;
    }
    if (state == PermissionState.restricted) {
      return PickerPermissionState.restricted;
    }
    return PickerPermissionState.denied;
  }
}

/// 基于 `photo_manager` 的媒体仓库。
///
/// 负责相册读取、分页加载和内建过滤逻辑。
class PhotoManagerMediaRepository {
  /// 读取当前过滤条件下的相册列表。
  Future<List<PickerAlbum>> loadAlbums(PickerFilterConfig filterConfig) async {
    final paths = await PhotoManager.getAssetPathList(
      type: pickerRequestTypeFromMediaTypes(filterConfig.mediaTypes),
      hasAll: true,
      // 按创建时间降序（时间最新的在最前面），保证各端排序一致。
      filterOption: FilterOptionGroup(
        orders: [OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );
    final albums = <PickerAlbum>[];
    for (final path in paths) {
      final count = await path.assetCountAsync;
      if (count == 0) {
        continue;
      }
      final coverItems = await path.getAssetListRange(start: 0, end: 1);
      final localizedName = localizeAlbumName(path.name, isAll: path.isAll);
      albums.add(
        PickerAlbum(
          id: path.id,
          name: localizedName,
          count: count,
          entity: path,
          cover: coverItems.isEmpty ? null : coverItems.first,
        ),
      );
    }
    return albums;
  }

  /// 读取指定相册的一页媒体数据。
  ///
  /// 为了保证经过查询拦截器后仍尽量补齐一页的可见数据，
  /// 这里会在必要时继续读取后续原始分页。
  Future<PickerPageResult> loadPage({
    required PickerAlbum album,
    required PickerFilterConfig filterConfig,
    required int rawPage,
    required int visibleCount,
  }) async {
    final items = <PickerMediaItem>[];
    var currentRawPage = rawPage;
    var exhausted = false;

    while (items.length < filterConfig.pageSize && !exhausted) {
      final chunk = await album.entity!.getAssetListPaged(
        page: currentRawPage,
        size: filterConfig.pageSize,
      );
      if (chunk.isEmpty) {
        exhausted = true;
        break;
      }

      for (final asset in chunk) {
        if (!_matchesMediaType(asset.type, filterConfig.mediaTypes)) {
          continue;
        }
        final fileSize = await _readFileSizeIfNeeded(
          asset,
          filterConfig.minFileSizeBytes != null,
        );
        final item = PickerMediaItem.fromAssetEntity(
          asset,
          fileSizeBytes: fileSize,
        );
        if (!_passesBuiltInFilter(item, filterConfig)) {
          continue;
        }
        final allowed = await _passesQueryInterceptor(
          item: item,
          album: album,
          filterConfig: filterConfig,
          requestedPage: currentRawPage,
          acceptedCount: visibleCount + items.length,
        );
        if (!allowed) {
          continue;
        }
        items.add(item);
        if (items.length >= filterConfig.pageSize) {
          break;
        }
      }

      exhausted = chunk.length < filterConfig.pageSize;
      currentRawPage += 1;
    }

    return PickerPageResult(
      items: items,
      nextRawPage: currentRawPage,
      isExhausted: exhausted,
    );
  }

  /// 判断底层资源类型是否命中当前允许展示的媒体类型。
  bool _matchesMediaType(AssetType type, Set<PickerMediaType> requestedTypes) {
    switch (type) {
      case AssetType.image:
      case AssetType.other:
        return requestedTypes.contains(PickerMediaType.image);
      case AssetType.video:
        return requestedTypes.contains(PickerMediaType.video);
      case AssetType.audio:
        return requestedTypes.contains(PickerMediaType.audio);
    }
  }

  /// 执行组件内建过滤条件。
  bool _passesBuiltInFilter(
    PickerMediaItem item,
    PickerFilterConfig filterConfig,
  ) {
    final duration = item.duration;
    if (filterConfig.filterZeroDuration &&
        item.type != PickerMediaType.image &&
        duration == Duration.zero) {
      return false;
    }
    if (filterConfig.minDuration != null &&
        duration < filterConfig.minDuration!) {
      return false;
    }
    if (filterConfig.maxDuration != null &&
        duration > filterConfig.maxDuration!) {
      return false;
    }
    if (filterConfig.minFileSizeBytes != null &&
        (item.fileSizeBytes ?? 0) < filterConfig.minFileSizeBytes!) {
      return false;
    }
    return true;
  }

  /// 执行查询拦截器。
  Future<bool> _passesQueryInterceptor({
    required PickerMediaItem item,
    required PickerAlbum album,
    required PickerFilterConfig filterConfig,
    required int requestedPage,
    required int acceptedCount,
  }) async {
    final interceptor = filterConfig.queryInterceptor;
    if (interceptor == null) {
      return true;
    }
    return interceptor(
      item,
      PickerQueryContext(
        albumId: album.id,
        albumName: album.name,
        mediaTypes: filterConfig.mediaTypes,
        requestedPage: requestedPage,
        pageSize: filterConfig.pageSize,
        acceptedCount: acceptedCount,
      ),
    );
  }

  /// 按需读取文件大小。
  ///
  /// 只有在配置了最小文件大小过滤时才会触发真正的文件读取。
  Future<int?> _readFileSizeIfNeeded(AssetEntity asset, bool shouldRead) async {
    if (!shouldRead) {
      return null;
    }
    final file = await asset.file;
    return file?.lengthSync();
  }
}

/// 基于 `file_picker` 的设备文件选择服务。
///
/// 在 iOS 上用于从“文件”App 中“在我的 iPhone 上”位置选取媒体文件。
class DeviceFilePickerService {
  /// 调用系统文件选择器，返回选中的媒体列表。
  ///
  /// [mediaTypes] 用于限定可选文件类型；[allowMultiple] 控制是否允许多选；
  /// [maxSelectionCount] 在多选模式下限制最大数量。
  Future<List<PickerMediaItem>> pickFiles({
    required Set<PickerMediaType> mediaTypes,
    required bool allowMultiple,
    int? maxSelectionCount,
  }) async {
    final allowedExtensions = _resolveAllowedExtensions(mediaTypes);

    // 当提供 allowedExtensions 时，file_picker 要求 type 必须为 FileType.custom。
    final List<PlatformFile> pickedFiles;
    if (allowMultiple) {
      pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions.isEmpty ? null : allowedExtensions,
      );
    } else {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: allowedExtensions.isEmpty ? null : allowedExtensions,
      );
      pickedFiles = picked == null
          ? const <PlatformFile>[]
          : <PlatformFile>[picked];
    }

    if (pickedFiles.isEmpty) {
      return const <PickerMediaItem>[];
    }

    final items = <PickerMediaItem>[];
    for (final picked in pickedFiles) {
      final path = picked.path;
      if (path == null || path.isEmpty) {
        continue;
      }
      final file = File(path);
      if (!file.existsSync()) {
        continue;
      }
      final item = PickerMediaItem.fromFile(
        file,
        title: picked.name,
        fileSizeBytes: picked.lengthSync() ?? file.lengthSync(),
      );
      if (!_matchesMediaTypes(item.type, mediaTypes)) {
        continue;
      }
      items.add(item);
      if (maxSelectionCount != null && items.length >= maxSelectionCount) {
        break;
      }
    }
    return items;
  }

  /// 根据媒体类型集合构建允许的文件扩展名列表。
  List<String> _resolveAllowedExtensions(Set<PickerMediaType> mediaTypes) {
    final extensions = <String>[];
    if (mediaTypes.contains(PickerMediaType.image)) {
      extensions.addAll(const <String>[
        'jpg',
        'jpeg',
        'png',
        'gif',
        'webp',
        'heic',
        'heif',
        'bmp',
        'tiff',
        'tif',
      ]);
    }
    if (mediaTypes.contains(PickerMediaType.video)) {
      extensions.addAll(const <String>[
        'mp4',
        'mov',
        'avi',
        'mkv',
        'flv',
        'wmv',
        'm4v',
        '3gp',
        'mpeg',
        'mpg',
      ]);
    }
    if (mediaTypes.contains(PickerMediaType.audio)) {
      extensions.addAll(const <String>[
        'mp3',
        'wav',
        'aac',
        'm4a',
        'flac',
        'ogg',
        'opus',
        'aiff',
        'aif',
      ]);
    }
    return extensions;
  }

  /// 判断媒体类型是否命中允许集合。
  bool _matchesMediaTypes(
    PickerMediaType type,
    Set<PickerMediaType> allowedTypes,
  ) {
    return allowedTypes.contains(type);
  }
}
