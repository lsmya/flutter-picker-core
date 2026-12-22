# flutter_picker_core

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20OpenHarmony-07C160)

基于 `photo_manager` 封装的 Flutter 媒体选择器，提供图片、视频、音频三类资源的统一选择体验，内置微信风格选择器 UI 与链式 Builder API。

## 特性

- **统一媒体选择**：支持图片、视频、音频的单选、多选与混合选择
- **链式 Builder API**：`MediaSelector.chooseImage().title(...).maxSelectionCount(9).show(context)`，配置与调用语义清晰
- **微信风格 UI**：网格布局、相册切换面板、图片/视频预览页、底部弹出式页面转场
- **过滤与拦截**：支持查询拦截器、选择拦截器、时长/大小过滤、零时长过滤、分页加载
- **权限处理**：Android 13+ 按 `mediaTypes` 动态申请权限；Android 14+ 部分授权自动拉起系统授权/资源管理界面；支持权限异常态与有限授权管理
- **页面级缩略图缓存**：滚动返回不重复请求，页面销毁自动释放，容量可配置
- **内置视频播放页**：支持网络视频与本地文件播放
- **多端适配**：Android / iOS / OpenHarmony，支持折叠屏布局，iOS 纯音频选择自动走系统文件选择器
- **系统相册中文化**：内置常见相册英文名到中文名的兜底映射

## 目录

- [安装](#安装)
- [快速开始](#快速开始)
- [平台配置](#平台配置)
- [核心概念](#核心概念)
- [链式配置方法](#链式配置方法)
- [选择结果与模型](#选择结果与模型)
- [视频播放](#视频播放)
- [示例工程](#示例工程)
- [FAQ](#faq)
- [License](#license)

## 安装

在宿主工程的 `pubspec.yaml` 中添加依赖：

```yaml
dependencies:
  flutter_picker_core: ^1.0.0
```

或以 git 方式接入：

```yaml
dependencies:
  flutter_picker_core:
    git:
      url: git@github.com:lsmya/flutter-picker-core.git
```

安装依赖：

```bash
flutter pub get
```

说明：

- `photo_manager`、`file_picker`、`video_player` 已作为内部依赖声明，业务侧通常无需重复添加。
- **鸿蒙端视频播放**：pub.dev 上的 `video_player` 不含 OpenHarmony 实现，鸿蒙工程需在 `pubspec.yaml` 中叠加 SIG 适配版（见下方 [OpenHarmony 配置](#openharmony-modulejson5)）。

## 快速开始

### 导入

```dart
import 'package:flutter_picker_core/flutter_picker_core.dart';
```

### 单选图片

```dart
final image = await MediaSelector.chooseImage()
    .title('选择头像')
    .crossAxisCount(4)
    .show(context);

if (image != null) {
  final file = await image.file();
  debugPrint('已选择：${file?.path}');
}
```

### 多选图片

```dart
final images = await MediaSelector.chooseImages()
    .title('选择图片')
    .maxSelectionCount(9)
    .maxSelectionReachedBehavior(PickerMaxSelectionReachedBehavior.mask)
    .maxSelectionReachedMessage('最多选择 9 张图片')
    .show(context);
```

### 图片 / 视频混合选择

```dart
final items = await MediaSelector.chooseMultipleMedia()
    .title('选择素材')
    .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
    .maxSelectionCount(9)
    .show(context);

if (items != null) {
  for (final item in items) {
    final file = await item.file();
    debugPrint('${item.title}: ${file?.path}');
  }
}
```

### 音频选择

```dart
final audio = await MediaSelector.chooseAudio()
    .title('选择音频')
    .show(context);
```

### 过滤与拦截

```dart
final items = await MediaSelector.chooseMultipleMedia()
    .title('选择素材')
    .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
    .maxSelectionCount(9)
    .minDuration(const Duration(seconds: 3))
    .maxDuration(const Duration(minutes: 5))
    .filterZeroDuration(true)
    .queryInterceptor((media, context) {
      // 隐藏 GIF
      return !media.title.toLowerCase().endsWith('.gif');
    })
    .selectionInterceptor((media, context) {
      if (context.selectedItems.length >= 3) {
        return const PickerInterceptResult.blocked(message: '最多选择 3 项');
      }
      return const PickerInterceptResult.allowed();
    })
    .show(context);
```

### 权限异常自定义

```dart
final items = await MediaSelector.chooseImages()
    .title('选择图片')
    .onPermissionDenied((state) async {
      debugPrint('权限状态：$state');
    })
    .enableOpenSettingsAction(true)
    .enableManageLimitedAction(true)
    .deniedTitle('需要相册访问权限')
    .deniedDescription('请授权访问相册后再继续选择')
    .show(context);
```

## 平台配置

### Android `AndroidManifest.xml`

```xml
<!-- Android 12 及以下媒体读取权限 -->
<uses-permission
    android:name="android.permission.READ_EXTERNAL_STORAGE"
    android:maxSdkVersion="32" />

<!-- Android 13+ 图片 / 视频 / 音频权限 -->
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
<uses-permission android:name="android.permission.READ_MEDIA_VIDEO" />
<uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />

<!-- Android 14+ 部分授权必需 -->
<uses-permission android:name="android.permission.READ_MEDIA_VISUAL_USER_SELECTED" />

<!-- 如需兼容旧版写入场景，可按业务需要保留 -->
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
```

> **Android 14+ 注意**：必须声明 `READ_MEDIA_VISUAL_USER_SELECTED`。如果用户在系统弹窗中选择了“选择照片和视频”等部分授权，系统只允许读取用户勾选的资源；选择器每次打开前检测到 `limited` 状态时会主动拉起系统授权/资源管理界面，用户可补选资源或改为允许全部。

Android 13+ 会根据 `mediaTypes` 动态申请对应权限：

| `mediaTypes` | 申请的权限 |
| --- | --- |
| `{image}` | `READ_MEDIA_IMAGES` |
| `{video}` | `READ_MEDIA_VIDEO` |
| `{audio}` | `READ_MEDIA_AUDIO` |
| `{image, video}` | `READ_MEDIA_IMAGES` + `READ_MEDIA_VIDEO` |
| `{image, audio}` | `READ_MEDIA_IMAGES` + `READ_MEDIA_AUDIO` |
| `{video, audio}` | `READ_MEDIA_VIDEO` + `READ_MEDIA_AUDIO` |
| `{image, video, audio}` | 全部媒体权限 |

### iOS `Info.plist`

```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>需要访问照片、视频和音频资源以供选择</string>

<!-- 如需保存资源到系统相册 -->
<key>NSPhotoLibraryAddUsageDescription</key>
<string>需要将资源保存到系统相册</string>
```

iOS 纯音频选择（`chooseAudio` / `chooseAudios`）会自动打开系统“文件”选择器，无需额外相册权限配置。

### OpenHarmony `module.json5`

```json5
"requestPermissions": [
  {
    "name": "ohos.permission.READ_IMAGEVIDEO",
    "reason": "$string:image_reason",
    "usedScene": {
      "when": "inuse"
    }
  }
]
```

使用网络视频播放（`MediaSelector.openVideo(url: ...)`）时，还需声明网络权限：

```json5
{ "name": "ohos.permission.INTERNET" }
```

#### 鸿蒙端视频播放叠加配置

pub.dev 的 `video_player` 不包含 OpenHarmony 实现，鸿蒙工程需要在宿主 `pubspec.yaml` 中通过 `dependency_overrides` 叠加 OpenHarmony SIG 适配版（含 `video_player_ohos` 鸿蒙播放实现及关键修复）：

```yaml
dependency_overrides:
  video_player:
    git:
      url: https://gitcode.com/openharmony-sig/flutter_packages.git
      path: packages/video_player/video_player
      ref: video_player-v2.14.0-ohos-1.0.0
```

> 不叠加该配置时，Android / iOS 不受任何影响；仅鸿蒙端 `openVideo` 无法播放。待 `video_player_ohos`（≥1.0.1）发布到 pub.dev 后，将改为直接依赖 hosted 双包，届时可移除该 override。

## 核心概念

### Builder 入口

| 入口 | 返回值 | 说明 |
| --- | --- | --- |
| `MediaSelector.chooseImage()` | `MediaSelectorSingleBuilder` | 单选图片 |
| `MediaSelector.chooseVideo()` | `MediaSelectorSingleBuilder` | 单选视频 |
| `MediaSelector.chooseAudio()` | `MediaSelectorSingleBuilder` | 单选音频 |
| `MediaSelector.chooseMedia({mediaTypes})` | `MediaSelectorMixedSingleBuilder` | 单选混合媒体 |
| `MediaSelector.chooseImages()` | `MediaSelectorMultipleBuilder` | 多选图片 |
| `MediaSelector.chooseVideos()` | `MediaSelectorMultipleBuilder` | 多选视频 |
| `MediaSelector.chooseAudios()` | `MediaSelectorMultipleBuilder` | 多选音频 |
| `MediaSelector.chooseMultipleMedia({mediaTypes})` | `MediaSelectorMixedMultipleBuilder` | 多选混合媒体 |

`show(context)` 返回值：

- 单选 Builder：`Future<PickerMediaItem?>`，取消或未选择返回 `null`
- 多选 Builder：`Future<List<PickerMediaItem>?>`，取消或未选择返回 `null`

### 枚举与回调

| 类型 | 说明 |
| --- | --- |
| `PickerMediaType` | `image` / `video` / `audio` |
| `PickerSelectionMode` | `single` / `multiple` |
| `PickerMaxSelectionReachedBehavior` | `toast`（提示文案） / `mask`（禁选蒙层） |
| `PickerPermissionState` | `authorized` / `limited` / `denied` / `restricted` |
| `PickerSelectionInterceptor` | `(PickerMediaItem media, PickerSelectionContext context) => FutureOr<PickerInterceptResult>` |
| `PickerQueryInterceptor` | `(PickerMediaItem media, PickerQueryContext context) => FutureOr<bool>` |
| `PickerPermissionDeniedCallback` | `(PickerPermissionState state) => FutureOr<void>` |

## 链式配置方法

### 公共方法

所有 Builder 均支持：

| 方法 | 说明 |
| --- | --- |
| `.title(String)` | 页面标题 |
| `.crossAxisCount(int)` | 网格每行显示数量，默认 `4` |
| `.gridSpacing(double)` | 网格间距，默认 `2` |
| `.albumPanelMaxHeight(double)` | 相册面板最大高度，默认 `360` |
| `.thumbnailCacheMaxEntries(int)` | 页面级缩略图缓存最大条目数，默认 `300` |
| `.pageSize(int)` | 每页加载数量，默认 `60` |
| `.selectionInterceptor(...)` | 设置选择拦截器 |
| `.clearSelectionInterceptor()` | 清空选择拦截器 |
| `.queryInterceptor(...)` | 设置查询拦截器 |
| `.clearQueryInterceptor()` | 清空查询拦截器 |
| `.minDuration(Duration)` | 设置最小时长 |
| `.clearMinDuration()` | 清空最小时长 |
| `.maxDuration(Duration)` | 设置最大时长 |
| `.clearMaxDuration()` | 清空最大时长 |
| `.minFileSizeBytes(int)` | 设置最小文件大小（字节） |
| `.clearMinFileSizeBytes()` | 清空最小文件大小 |
| `.filterZeroDuration(bool)` | 是否过滤 0 时长音视频，默认 `true` |
| `.onPermissionDenied(...)` | 设置权限拒绝回调 |
| `.clearOnPermissionDenied()` | 清空权限拒绝回调 |
| `.enableOpenSettingsAction(bool)` | 是否展示“前往设置”入口，默认 `true` |
| `.enableManageLimitedAction(bool)` | 是否展示“管理有限授权”入口，默认 `true` |
| `.deniedTitle(String)` | 权限异常标题 |
| `.deniedDescription(String)` | 权限异常描述 |
| `.show(BuildContext)` | 打开选择器并返回结果 |

### 多选专属方法

`MediaSelectorMultipleBuilder` 与 `MediaSelectorMixedMultipleBuilder` 额外支持：

| 方法 | 说明 |
| --- | --- |
| `.maxSelectionCount(int)` | 最大选择数量，默认 `9` |
| `.maxSelectionReachedBehavior(PickerMaxSelectionReachedBehavior)` | 达到上限后的反馈策略，默认 `mask` |
| `.maxSelectionReachedMessage(String)` | 达到上限时的提示文案 |

### 混合媒体专属方法

`MediaSelectorMixedSingleBuilder` 与 `MediaSelectorMixedMultipleBuilder` 额外支持：

| 方法 | 说明 |
| --- | --- |
| `.mediaTypes(Set<PickerMediaType>)` | 动态覆盖允许展示的媒体类型 |

> `chooseImage()` / `chooseVideo()` / `chooseAudio()` 等强语义入口不允许修改 `mediaTypes`，只有混合入口开放该能力。

## 选择结果与模型

### `PickerMediaItem`

| 字段 / 方法 | 类型 | 说明 |
| --- | --- | --- |
| `id` | `String` | 媒体唯一标识 |
| `type` | `PickerMediaType` | 媒体类型 |
| `title` | `String` | 文件标题或名称 |
| `duration` | `Duration` | 时长 |
| `width` / `height` | `int` | 原始宽高 |
| `orientation` | `int` | 旋转角度（0/90/180/270） |
| `displayWidth` / `displayHeight` | `int` | 显示方向宽高 |
| `encodedWidth` / `encodedHeight` | `int` | 编码帧宽高 |
| `fileSizeBytes` | `int?` | 文件大小（字节） |
| `createDateTime` / `modifiedDateTime` | `DateTime` | 创建 / 修改时间 |
| `assetEntity` | `AssetEntity?` | 相册来源的原始资源对象 |
| `sourceFile` | `File?` | 文件系统来源的本地文件 |
| `isImage` / `isVideo` / `isAudio` | `bool` | 类型判断 |
| `isFromFileSystem` | `bool` | 是否文件系统来源 |
| `file()` | `Future<File?>` | 读取底层文件（视频取原始文件） |
| `thumbnailData({size, quality})` | `Future<Uint8List?>` | 读取缩略图字节 |

示例：

```dart
final items = await MediaSelector.chooseMultipleMedia()
    .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
    .show(context);

for (final item in items ?? const <PickerMediaItem>[]) {
  final file = await item.file();
  final thumb = await item.thumbnailData(
    size: const ThumbnailSize.square(200),
    quality: 80,
  );
  debugPrint('${item.type} ${item.displayWidth}x${item.displayHeight} ${file?.path} ${thumb?.length}');
}
```

## 视频播放

`MediaSelector.openVideo` 会打开内置视频播放页，支持网络地址与本地文件：

```dart
// 网络视频
await MediaSelector.openVideo(
  context,
  url: 'https://example.com/video.mp4',
  videoName: '示例视频',
);

// 本地文件
final file = await item.file();
if (file != null) {
  await MediaSelector.openVideo(
    context,
    url: null,
    file: file,
    videoName: item.title,
  );
}
```

## 示例工程

仓库内提供了完整示例工程 [example](example/)，覆盖所有入口、链式配置、拦截器、权限配置与视频播放：

```bash
cd example
fvm flutter pub get
fvm flutter run -d <deviceId>
```

示例工程已包含 `android/`、`ios/`、`ohos/` 三个平台目录及对应权限配置。

## FAQ

### 为什么返回值可能是 `null`？

- 用户主动点击取消
- 用户关闭页面但没有完成选择
- 单选模式下没有实际选中资源

### 为什么 iOS 上选音频没有打开相册页面？

iOS 相册中的音频资源非常有限，因此纯音频选择会自动打开系统“文件”选择器，从“在我的 iPhone 上”等位置选取文件。

### Android 14+ 为什么切换图片/视频后列表是空的？

Android 14+ 如果用户选择“选择照片和视频”等部分授权，系统只允许读取用户勾选的资源。本库在每次打开选择器前检测到 `limited` 状态时会主动拉起系统授权/资源管理界面，用户补选对应类型资源或改为“允许全部”后即可正常显示。同时宿主必须声明 `READ_MEDIA_VISUAL_USER_SELECTED`。

### 为什么 `show(context)` 放在链式调用最后？

前面的链式调用只描述配置，只有真正打开页面时才需要 `BuildContext`，符合“先配置，再执行”的使用习惯。

### 缩略图缓存什么时候释放？

缩略图缓存仅在当前选择器页面生命周期内存在，页面销毁时自动清空，不会在应用全局长期驻留。

### 为什么只有混合入口可以修改 `mediaTypes`？

为了保持 API 语义稳定：`chooseImage()` 应始终表示选择图片，只有混合入口才开放媒体类型覆盖能力。

## License

详见 [LICENSE](LICENSE)。
