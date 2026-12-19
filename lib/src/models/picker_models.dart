import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

/// 选择器主题风格。
enum PickerThemeStyle { wechat }

/// 选择模式。
enum PickerSelectionMode { single, multiple }

/// 达到最大选择数量后的反馈策略。
enum PickerMaxSelectionReachedBehavior { toast, mask }

/// 支持的媒体类型。
enum PickerMediaType { image, video, audio }

/// 统一的权限状态枚举。
enum PickerPermissionState { authorized, limited, denied, restricted }

/// 选择拦截器。
///
/// 在用户点击某个媒体时触发，可同步或异步地决定该媒体是否允许被选中。
typedef PickerSelectionInterceptor =
    FutureOr<PickerInterceptResult> Function(
      PickerMediaItem media,
      PickerSelectionContext context,
    );

/// 查询拦截器。
///
/// 在媒体进入可见列表之前触发，返回 `false` 时该媒体不会展示。
typedef PickerQueryInterceptor =
    FutureOr<bool> Function(PickerMediaItem media, PickerQueryContext context);

/// 权限拒绝回调。
typedef PickerPermissionDeniedCallback =
    FutureOr<void> Function(PickerPermissionState state);

/// 拦截器返回结果。
class PickerInterceptResult {
  /// 创建拦截结果。
  const PickerInterceptResult({required this.allowed, this.message});

  /// 创建“允许继续”的结果。
  const PickerInterceptResult.allowed({this.message}) : allowed = true;

  /// 创建“阻止继续”的结果。
  const PickerInterceptResult.blocked({this.message}) : allowed = false;

  /// 是否允许继续执行。
  final bool allowed;

  /// 附带给用户展示的提示文案。
  final String? message;
}

/// 对外暴露的稳定媒体模型。
///
/// 该对象对 `AssetEntity` 做了一层轻封装，方便业务方直接读取常用字段，
/// 同时保留原始资源对象以支持进一步处理。
///
/// 对于非相册来源（如 iOS 文件 App 中“在我的 iPhone 上”选取的文件），
/// 使用 [PickerMediaItem.fromFile] 构建，此时 [assetEntity] 为 `null`，
/// 底层文件由 [sourceFile] 提供。
class PickerMediaItem {
  /// 创建媒体项。
  PickerMediaItem({
    required this.id,
    required this.type,
    required this.title,
    required this.duration,
    required this.width,
    required this.height,
    this.orientation = 0,
    required this.createDateTime,
    required this.modifiedDateTime,
    this.assetEntity,
    this.sourceFile,
    this.fileSizeBytes,
  });

  /// 通过 `photo_manager` 的 `AssetEntity` 构建媒体项。
  factory PickerMediaItem.fromAssetEntity(
    AssetEntity asset, {
    int? fileSizeBytes,
  }) {
    return PickerMediaItem(
      id: asset.id,
      type: _mapAssetType(asset.type),
      title: asset.title ?? '',
      duration: Duration(seconds: asset.duration),
      width: asset.width,
      height: asset.height,
      orientation: asset.orientation,
      createDateTime: asset.createDateTime,
      modifiedDateTime: asset.modifiedDateTime,
      assetEntity: asset,
      fileSizeBytes: fileSizeBytes,
    );
  }

  /// 通过本地 [File] 构建媒体项。
  ///
  /// 用于 iOS 文件 App 中“在我的 iPhone 上”等非相册来源的文件。
  /// [type] 用于显式指定媒体类型，若不提供则按文件扩展名推断。
  factory PickerMediaItem.fromFile(
    File file, {
    PickerMediaType? type,
    String? title,
    Duration duration = Duration.zero,
    int width = 0,
    int height = 0,
    DateTime? createDateTime,
    DateTime? modifiedDateTime,
    int? fileSizeBytes,
  }) {
    final resolvedType = type ?? _inferMediaTypeFromFile(file);
    final resolvedTitle = title ?? _basename(file.path);
    final stat = file.statSync();
    return PickerMediaItem(
      id: file.path,
      type: resolvedType,
      title: resolvedTitle,
      duration: duration,
      width: width,
      height: height,
      createDateTime: createDateTime ?? stat.changed,
      modifiedDateTime: modifiedDateTime ?? stat.modified,
      assetEntity: null,
      sourceFile: file,
      fileSizeBytes: fileSizeBytes ?? stat.size,
    );
  }

  /// 媒体唯一标识。
  final String id;

  /// 媒体类型。
  final PickerMediaType type;

  /// 文件标题或名称。
  final String title;

  /// 媒体时长。
  final Duration duration;

  /// 媒体宽度。
  final int width;

  /// 媒体高度。
  final int height;

  /// 媒体旋转角度（顺时针），取值 0 / 90 / 180 / 270。
  ///
  /// - 视频选择结果由选择器解析视频容器（tkhd 旋转矩阵）得到真实角度，
  ///   iOS 相册来源同样有效；无法解析时（iCloud 未下载、非常规容器）
  ///   回退相册列值（Android/鸿蒙为 ORIENTATION，iOS 为 0）或 0；
  /// - Android / 鸿蒙相册来源的 [width] / [height] 为未旋转的原始编码尺寸
  ///   （角度为 90/270 时宽高互换）；iOS / macOS 相册来源的宽高已是显示方向；
  /// - 文件系统来源（[fromFile]）的视频同样解析容器得到，图片为 0。
  final int orientation;

  /// 创建时间。
  final DateTime createDateTime;

  /// 修改时间。
  final DateTime modifiedDateTime;

  /// 文件大小，单位为字节。
  final int? fileSizeBytes;

  /// 原始资源对象。
  ///
  /// 当媒体来自系统相册时非空；当媒体来自文件系统（如 iOS 文件 App）时为 `null`，
  /// 此时底层文件由 [sourceFile] 提供。
  final AssetEntity? assetEntity;

  /// 底层文件对象（非相册来源时使用）。
  ///
  /// 当 [assetEntity] 为 `null` 时，该字段持有实际的本地文件。
  final File? sourceFile;

  /// 是否为图片。
  bool get isImage => type == PickerMediaType.image;

  /// 是否为视频。
  bool get isVideo => type == PickerMediaType.video;

  /// 是否为音频。
  bool get isAudio => type == PickerMediaType.audio;

  /// 是否为文件系统来源（非相册）。
  bool get isFromFileSystem => assetEntity == null && sourceFile != null;

  /// 读取底层文件对象。
  ///
  /// 视频必须取原始文件（[AssetEntity.originFile]）：iOS 上 `file` 走
  /// `requestAVAssetForVideo`，相册中被编辑过的视频会返回 AVComposition，
  /// photo_manager 随即用 AVAssetExportSession 转码（HEVC→H.264、4K→1080p），
  /// 且导出未应用 videoComposition 导致旋转矩阵丢失——竖拍视频上传后会压缩变形。
  /// 图片保持 `file`：HEIC 原件若直接上传，部分平台无法解码。
  Future<File?> file() async {
    final file = sourceFile;
    if (file != null) {
      return file;
    }
    final asset = assetEntity;
    if (asset == null) {
      return null;
    }
    return asset.type == AssetType.video ? asset.originFile : asset.file;
  }

  /// 读取缩略图字节数据。
  ///
  /// [quality] 仅对 JPEG 编码生效（0-100），生成列表用的小图时可调低。
  Future<Uint8List?> thumbnailData({
    ThumbnailSize size = const ThumbnailSize.square(300),
    int quality = 100,
  }) {
    if (assetEntity == null) {
      return Future<Uint8List?>.value();
    }
    return assetEntity!.thumbnailDataWithSize(size, quality: quality);
  }

  /// [width] / [height] 是否已是显示方向尺寸。
  ///
  /// photo_manager 在 iOS/macOS 上报的宽高已应用旋转（显示方向），
  /// Android/鸿蒙上报的是未旋转的编码帧尺寸；文件来源（[fromFile]）
  /// 的宽高按编码帧语义处理。
  bool get _widthHeightIsDisplay =>
      assetEntity != null && (Platform.isIOS || Platform.isMacOS);

  /// 旋转角度为 90/270 时宽高互换。
  bool get _swapped => orientation == 90 || orientation == 270;

  /// 编码帧宽度（视频文件内真实的像素宽度）。
  ///
  /// iOS 相册来源的 [width] 为显示方向，角度为 90/270 时交换换算；
  /// Android/鸿蒙相册来源与文件来源的 [width] 本身即编码帧，直接返回。
  int get encodedWidth {
    if (!_widthHeightIsDisplay || !_swapped) {
      return width;
    }
    return height;
  }

  /// 编码帧高度（视频文件内真实的像素高度）。
  int get encodedHeight {
    if (!_widthHeightIsDisplay || !_swapped) {
      return height;
    }
    return width;
  }

  /// 显示方向宽度（播放时呈现的宽度）。
  int get displayWidth {
    if (_widthHeightIsDisplay || !_swapped) {
      return width;
    }
    return height;
  }

  /// 显示方向高度（播放时呈现的高度）。
  int get displayHeight {
    if (_widthHeightIsDisplay || !_swapped) {
      return height;
    }
    return width;
  }

  /// 返回替换了指定字段的副本。
  PickerMediaItem copyWith({int? orientation}) {
    return PickerMediaItem(
      id: id,
      type: type,
      title: title,
      duration: duration,
      width: width,
      height: height,
      orientation: orientation ?? this.orientation,
      createDateTime: createDateTime,
      modifiedDateTime: modifiedDateTime,
      assetEntity: assetEntity,
      sourceFile: sourceFile,
      fileSizeBytes: fileSizeBytes,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PickerMediaItem && other.id == id && other.type == type);
  }

  @override
  int get hashCode => Object.hash(id, type);

  /// 将 `AssetType` 映射为对外统一的媒体类型。
  static PickerMediaType _mapAssetType(AssetType type) {
    switch (type) {
      case AssetType.video:
        return PickerMediaType.video;
      case AssetType.audio:
        return PickerMediaType.audio;
      case AssetType.image:
      case AssetType.other:
        return PickerMediaType.image;
    }
  }

  /// 按文件扩展名推断媒体类型。
  static PickerMediaType _inferMediaTypeFromFile(File file) {
    final ext = file.path.split('.').last.toLowerCase();
    if (_imageExtensions.contains(ext)) {
      return PickerMediaType.image;
    }
    if (_videoExtensions.contains(ext)) {
      return PickerMediaType.video;
    }
    if (_audioExtensions.contains(ext)) {
      return PickerMediaType.audio;
    }
    return PickerMediaType.image;
  }

  /// 取路径最后一段作为文件名。
  static String _basename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx < 0 ? normalized : normalized.substring(idx + 1);
  }
}

/// 图片文件扩展名集合。
const Set<String> _imageExtensions = <String>{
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
};

/// 视频文件扩展名集合。
const Set<String> _videoExtensions = <String>{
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
};

/// 音频文件扩展名集合。
const Set<String> _audioExtensions = <String>{
  'mp3',
  'wav',
  'aac',
  'm4a',
  'flac',
  'ogg',
  'opus',
  'aiff',
  'aif',
};

/// 选择拦截器上下文。
class PickerSelectionContext {
  /// 创建选择上下文。
  const PickerSelectionContext({
    required this.selectedItems,
    required this.maxSelectionCount,
    required this.selectionMode,
    required this.mediaTypes,
  });

  /// 当前已选中的媒体列表。
  final List<PickerMediaItem> selectedItems;

  /// 最大允许选择数量。
  final int maxSelectionCount;

  /// 当前选择模式。
  final PickerSelectionMode selectionMode;

  /// 当前允许展示的媒体类型。
  final Set<PickerMediaType> mediaTypes;
}

/// 查询拦截器上下文。
class PickerQueryContext {
  /// 创建查询上下文。
  const PickerQueryContext({
    required this.albumId,
    required this.albumName,
    required this.mediaTypes,
    required this.requestedPage,
    required this.pageSize,
    required this.acceptedCount,
  });

  /// 当前相册 ID。
  final String albumId;

  /// 当前相册名称。
  final String albumName;

  /// 当前允许展示的媒体类型。
  final Set<PickerMediaType> mediaTypes;

  /// 当前正在读取的原始页码。
  final int requestedPage;

  /// 当前分页大小。
  final int pageSize;

  /// 当前分页流程中已经接受的可见媒体数量。
  final int acceptedCount;
}
