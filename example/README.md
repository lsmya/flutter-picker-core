# flutter_picker_core_example

`flutter_picker_core` 的示例工程，演示图片、视频、音频的选择以及混合选择的链式 API 用法。

## 包含示例

- 单选入口：`chooseImage` / `chooseVideo` / `chooseAudio` / `chooseMedia`
- 多选入口：`chooseImages` / `chooseVideos` / `chooseAudios` / `chooseMultipleMedia`
- 布局配置：`title`、`crossAxisCount`、`gridSpacing`、`albumPanelMaxHeight`、`thumbnailCacheMaxEntries`、`pageSize`
- 数量与反馈：`maxSelectionCount`、`maxSelectionReachedBehavior`（mask / toast）、`maxSelectionReachedMessage`
- 过滤配置：`minDuration`、`maxDuration`、`minFileSizeBytes`、`filterZeroDuration`、`queryInterceptor`
- 清空配置：`clearMinDuration`、`clearMaxDuration`、`clearMinFileSizeBytes`、`clearSelectionInterceptor`、`clearQueryInterceptor`、`clearOnPermissionDenied`
- 拦截与权限：`selectionInterceptor`、`onPermissionDenied`、`enableOpenSettingsAction`、`enableManageLimitedAction`、`deniedTitle`、`deniedDescription`
- 视频播放：`MediaSelector.openVideo`（网络视频与本地视频）
- 结果展示：缩略图、类型、来源、显示/编码尺寸、旋转角度、时长、大小、创建/修改时间、ID、文件路径

## 运行

```bash
cd example
fvm flutter pub get
fvm flutter run -d <deviceId>
```

## 平台配置

- Android：已在 `android/app/src/main/AndroidManifest.xml` 中声明媒体读取权限（`READ_EXTERNAL_STORAGE`、`READ_MEDIA_IMAGES`、`READ_MEDIA_VIDEO`、`READ_MEDIA_AUDIO`、Android 14+ 必需的部分授权权限 `READ_MEDIA_VISUAL_USER_SELECTED`）与网络权限。
- iOS：已在 `ios/Runner/Info.plist` 中声明 `NSPhotoLibraryUsageDescription` 与 `NSPhotoLibraryAddUsageDescription`。
- 鸿蒙：已使用 fvm `ohos-3.47.9` 生成 `ohos/` 平台目录，并在 `ohos/entry/src/main/module.json5` 中声明 `ohos.permission.INTERNET` 与 `ohos.permission.READ_IMAGEVIDEO`。

## 验证

```bash
fvm dart format lib test
fvm flutter analyze
fvm flutter test
```
