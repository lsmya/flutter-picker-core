import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_picker_core/flutter_picker_core.dart';

/// 示例应用入口。
void main() {
  runApp(const PickerExampleApp());
}

/// 示例应用根组件。
class PickerExampleApp extends StatelessWidget {
  /// 创建示例应用根组件。
  const PickerExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'flutter_picker_core 示例',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF07C160)),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

/// 示例首页。
///
/// 按入口类型分组展示所有媒体选择能力与链式配置方法，
/// 并在页面底部展示最近一次选择结果与完整媒体信息。
class HomePage extends StatefulWidget {
  /// 创建示例首页。
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

/// 示例首页状态。
class _HomePageState extends State<HomePage> {
  /// 最近一次选择操作的名称。
  String _lastActionName = '尚未操作';

  /// 最近一次选择返回的媒体列表。
  List<PickerMediaItem> _lastItems = const <PickerMediaItem>[];

  /// 最近一次选择结果的状态文案。
  String _lastResultText = '尚未选择任何媒体';

  /// 最近一次权限拒绝回调的状态文案。
  String _lastPermissionEvent = '暂无权限回调';

  /// 统一执行选择操作并更新页面结果展示。
  ///
  /// [actionName] 为本次操作名称；[action] 为真正执行选择并返回列表的函数。
  /// 异常会被捕获并展示在结果区域，避免未处理异常打断示例页面。
  Future<void> _runSelection(
    String actionName,
    Future<List<PickerMediaItem>?> Function() action,
  ) async {
    try {
      final items = await action();
      if (!mounted) {
        return;
      }
      _updateResult(actionName, items);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _lastActionName = actionName;
        _lastItems = const <PickerMediaItem>[];
        _lastResultText = '执行失败：$error';
      });
    }
  }

  /// 更新最近一次选择结果。
  ///
  /// [actionName] 为操作名称；[items] 为空表示用户取消或未选中任何资源。
  void _updateResult(String actionName, List<PickerMediaItem>? items) {
    setState(() {
      _lastActionName = actionName;
      _lastItems = items ?? const <PickerMediaItem>[];
      if (_lastItems.isEmpty) {
        _lastResultText = '已取消或未选择任何媒体';
      } else {
        _lastResultText = '已选择 ${_lastItems.length} 项';
      }
    });
  }

  /// 单选图片示例。
  Future<void> _chooseSingleImage() {
    return _runSelection('单选图片', () async {
      final item = await MediaSelector.chooseImage()
          .title('选择头像')
          .crossAxisCount(4)
          .gridSpacing(4)
          .show(context);
      return item == null ? null : <PickerMediaItem>[item];
    });
  }

  /// 单选视频示例。
  Future<void> _chooseSingleVideo() {
    return _runSelection('单选视频', () async {
      final item = await MediaSelector.chooseVideo()
          .title('选择视频')
          .show(context);
      return item == null ? null : <PickerMediaItem>[item];
    });
  }

  /// 单选音频示例。
  ///
  /// iOS 上纯音频选择会自动走系统“文件”选择器。
  Future<void> _chooseSingleAudio() {
    return _runSelection('单选音频', () async {
      final item = await MediaSelector.chooseAudio()
          .title('选择音频')
          .show(context);
      return item == null ? null : <PickerMediaItem>[item];
    });
  }

  /// 单选混合媒体示例。
  Future<void> _chooseSingleMixedMedia() {
    return _runSelection('单选混合媒体（图片 + 视频）', () async {
      final item = await MediaSelector.chooseMedia(
        mediaTypes: const {PickerMediaType.image, PickerMediaType.video},
      ).title('选择单个素材').show(context);
      return item == null ? null : <PickerMediaItem>[item];
    });
  }

  /// 多选图片示例（最多 9 张，达到上限后使用禁选蒙层）。
  Future<void> _chooseImages() {
    return _runSelection('多选图片（禁选蒙层）', () async {
      return MediaSelector.chooseImages()
          .title('选择图片')
          .maxSelectionCount(9)
          .maxSelectionReachedBehavior(PickerMaxSelectionReachedBehavior.mask)
          .maxSelectionReachedMessage('最多选择 9 张图片')
          .show(context);
    });
  }

  /// 多选视频示例（最多 3 个）。
  Future<void> _chooseVideos() {
    return _runSelection('多选视频', () async {
      return MediaSelector.chooseVideos()
          .title('选择视频')
          .maxSelectionCount(3)
          .maxSelectionReachedMessage('最多选择 3 个视频')
          .show(context);
    });
  }

  /// 多选音频示例（最多 5 个）。
  Future<void> _chooseAudios() {
    return _runSelection('多选音频', () async {
      return MediaSelector.chooseAudios()
          .title('选择音频')
          .maxSelectionCount(5)
          .show(context);
    });
  }

  /// 混合多选示例（图片 + 视频）。
  Future<void> _chooseMixedVisualMedia() {
    return _runSelection('混合多选（图片 + 视频）', () async {
      return MediaSelector.chooseMultipleMedia()
          .title('选择素材')
          .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
          .maxSelectionCount(9)
          .show(context);
    });
  }

  /// 混合多选示例（图片 + 视频 + 音频）。
  Future<void> _chooseAllMedia() {
    return _runSelection('混合多选（图片 + 视频 + 音频）', () async {
      return MediaSelector.chooseMultipleMedia()
          .title('选择任意媒体')
          .mediaTypes(const {
            PickerMediaType.image,
            PickerMediaType.video,
            PickerMediaType.audio,
          })
          .maxSelectionCount(6)
          .show(context);
    });
  }

  /// 自定义网格布局与缓存配置示例。
  Future<void> _chooseWithCustomUiConfig() {
    return _runSelection('自定义网格与缓存配置', () async {
      return MediaSelector.chooseImages()
          .title('自定义网格布局')
          .crossAxisCount(5)
          .gridSpacing(2)
          .albumPanelMaxHeight(360)
          .thumbnailCacheMaxEntries(500)
          .pageSize(30)
          .maxSelectionCount(12)
          .show(context);
    });
  }

  /// 达到上限后使用 Toast 提示的示例。
  Future<void> _chooseWithToastLimit() {
    return _runSelection('达到上限 Toast 提示', () async {
      return MediaSelector.chooseImages()
          .title('最多选择 2 张（Toast 提示）')
          .maxSelectionCount(2)
          .maxSelectionReachedBehavior(PickerMaxSelectionReachedBehavior.toast)
          .maxSelectionReachedMessage('最多只能选择 2 张图片')
          .show(context);
    });
  }

  /// 视频时长过滤示例。
  Future<void> _chooseFilteredVideos() {
    return _runSelection('视频时长过滤（3-60 秒）', () async {
      return MediaSelector.chooseVideos()
          .title('选择 3-60 秒视频')
          .maxSelectionCount(3)
          .minDuration(const Duration(seconds: 3))
          .maxDuration(const Duration(seconds: 60))
          .filterZeroDuration(true)
          .show(context);
    });
  }

  /// 图片最小文件大小过滤示例。
  Future<void> _chooseLargeImages() {
    return _runSelection('图片大小过滤（大于 100KB）', () async {
      return MediaSelector.chooseImages()
          .title('选择大于 100KB 的图片')
          .maxSelectionCount(9)
          .minFileSizeBytes(100 * 1024)
          .show(context);
    });
  }

  /// 查询拦截器示例：隐藏 GIF 与截图。
  Future<void> _chooseWithQueryInterceptor() {
    return _runSelection('查询拦截器（隐藏 GIF 与截图）', () async {
      return MediaSelector.chooseMultipleMedia()
          .title('过滤 GIF 和截图')
          .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
          .maxSelectionCount(9)
          .queryInterceptor((media, queryContext) {
            final lowerTitle = media.title.toLowerCase();
            if (lowerTitle.endsWith('.gif')) {
              return false;
            }
            if (lowerTitle.contains('screenshot') ||
                media.title.contains('截图')) {
              return false;
            }
            return true;
          })
          .show(context);
    });
  }

  /// 清空配置方法示例。
  ///
  /// 演示 clearMinDuration / clearMaxDuration / clearMinFileSizeBytes /
  /// clearSelectionInterceptor / clearQueryInterceptor / clearOnPermissionDenied，
  /// 先设置再清空，最终等价于未配置这些限制。
  Future<void> _chooseWithClearedConfig() {
    return _runSelection('清空配置方法', () async {
      return MediaSelector.chooseMultipleMedia()
          .title('清空配置示例')
          .mediaTypes(const {PickerMediaType.image, PickerMediaType.video})
          .minDuration(const Duration(seconds: 1))
          .clearMinDuration()
          .maxDuration(const Duration(minutes: 1))
          .clearMaxDuration()
          .minFileSizeBytes(1024)
          .clearMinFileSizeBytes()
          .selectionInterceptor(
            (media, selectionContext) =>
                const PickerInterceptResult.blocked(message: '已在链式配置中清空'),
          )
          .clearSelectionInterceptor()
          .queryInterceptor((media, queryContext) => false)
          .clearQueryInterceptor()
          .onPermissionDenied((state) {})
          .clearOnPermissionDenied()
          .show(context);
    });
  }

  /// 选择拦截器示例。
  ///
  /// 禁止选择音频，并通过上下文中的已选列表限制最多选择 3 项。
  Future<void> _chooseWithSelectionInterceptor() {
    return _runSelection('选择拦截器示例', () async {
      return MediaSelector.chooseMultipleMedia()
          .title('自定义选择拦截')
          .maxSelectionCount(6)
          .selectionInterceptor((media, selectionContext) {
            if (media.isAudio) {
              return const PickerInterceptResult.blocked(message: '暂不支持选择音频');
            }
            if (selectionContext.selectedItems.length >= 3) {
              return const PickerInterceptResult.blocked(
                message: '示例最多允许选择 3 项',
              );
            }
            return const PickerInterceptResult.allowed();
          })
          .show(context);
    });
  }

  /// 权限异常自定义配置示例。
  Future<void> _chooseWithPermissionConfig() {
    return _runSelection('权限异常自定义配置', () async {
      return MediaSelector.chooseImages()
          .title('权限配置示例')
          .onPermissionDenied((state) {
            if (!mounted) {
              return;
            }
            setState(() {
              _lastPermissionEvent = '权限被拒绝：${_permissionStateLabel(state)}';
            });
          })
          .enableOpenSettingsAction(true)
          .enableManageLimitedAction(true)
          .deniedTitle('需要相册访问权限')
          .deniedDescription('请授权访问相册后再继续选择图片')
          .show(context);
    });
  }

  /// 播放网络示例视频。
  Future<void> _openNetworkVideo() async {
    await MediaSelector.openVideo(
      context,
      url:
          'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
      videoName: '示例网络视频',
    );
  }

  /// 选择本地视频并打开内置播放页播放。
  Future<void> _pickAndPlayLocalVideo() async {
    final item = await MediaSelector.chooseVideo()
        .title('选择本地视频播放')
        .show(context);
    if (!mounted || item == null) {
      return;
    }
    final file = await item.file();
    if (!mounted) {
      return;
    }
    if (file == null) {
      setState(() {
        _lastActionName = '选择本地视频并播放';
        _lastItems = const <PickerMediaItem>[];
        _lastResultText = '未能读取所选视频的本地文件';
      });
      return;
    }
    _updateResult('选择本地视频并播放', <PickerMediaItem>[item]);
    await MediaSelector.openVideo(
      context,
      url: null,
      file: file,
      videoName: item.title,
    );
  }

  /// 构建结果区域顶部状态卡片。
  Widget _buildResultHeader(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('最近一次选择结果', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('操作：$_lastActionName', style: textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text('结果：$_lastResultText', style: textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              '权限回调：$_lastPermissionEvent',
              style: textTheme.bodySmall?.copyWith(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('flutter_picker_core 示例')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DemoSection(
                title: '单选入口',
                description:
                    '演示 chooseImage / chooseVideo / chooseAudio / chooseMedia',
                children: [
                  _DemoActionTile(
                    icon: Icons.image_outlined,
                    title: '单选图片',
                    subtitle:
                        'chooseImage + title + crossAxisCount + gridSpacing',
                    onTap: _chooseSingleImage,
                  ),
                  _DemoActionTile(
                    icon: Icons.videocam_outlined,
                    title: '单选视频',
                    subtitle: 'chooseVideo + title',
                    onTap: _chooseSingleVideo,
                  ),
                  _DemoActionTile(
                    icon: Icons.audiotrack_outlined,
                    title: '单选音频',
                    subtitle: 'chooseAudio（iOS 纯音频自动走系统文件选择器）',
                    onTap: _chooseSingleAudio,
                  ),
                  _DemoActionTile(
                    icon: Icons.collections_outlined,
                    title: '单选混合媒体',
                    subtitle: 'chooseMedia(mediaTypes: 图片 + 视频)',
                    onTap: _chooseSingleMixedMedia,
                  ),
                ],
              ),
              _DemoSection(
                title: '多选入口',
                description: '演示 chooseImages / chooseVideos / chooseAudios / chooseMultipleMedia',
                children: [
                  _DemoActionTile(
                    icon: Icons.photo_library_outlined,
                    title: '多选图片',
                    subtitle: '最多 9 张 + maxSelectionCount + mask 禁选蒙层',
                    onTap: _chooseImages,
                  ),
                  _DemoActionTile(
                    icon: Icons.video_library_outlined,
                    title: '多选视频',
                    subtitle: '最多 3 个 + maxSelectionReachedMessage',
                    onTap: _chooseVideos,
                  ),
                  _DemoActionTile(
                    icon: Icons.library_music_outlined,
                    title: '多选音频',
                    subtitle: '最多 5 个',
                    onTap: _chooseAudios,
                  ),
                  _DemoActionTile(
                    icon: Icons.filter_outlined,
                    title: '混合多选（图片 + 视频）',
                    subtitle: 'chooseMultipleMedia + mediaTypes',
                    onTap: _chooseMixedVisualMedia,
                  ),
                  _DemoActionTile(
                    icon: Icons.perm_media_outlined,
                    title: '混合多选（图片 + 视频 + 音频）',
                    subtitle: 'chooseMultipleMedia + 全类型 mediaTypes',
                    onTap: _chooseAllMedia,
                  ),
                ],
              ),
              _DemoSection(
                title: '布局与交互配置',
                description: '演示网格布局、相册面板高度、缩略图缓存与达到上限反馈策略',
                children: [
                  _DemoActionTile(
                    icon: Icons.grid_view_outlined,
                    title: '自定义网格与缓存配置',
                    subtitle: 'crossAxisCount + gridSpacing + albumPanelMaxHeight + thumbnailCacheMaxEntries + pageSize',
                    onTap: _chooseWithCustomUiConfig,
                  ),
                  _DemoActionTile(
                    icon: Icons.notifications_active_outlined,
                    title: '达到上限 Toast 提示',
                    subtitle: 'maxSelectionReachedBehavior(toast) + maxSelectionReachedMessage',
                    onTap: _chooseWithToastLimit,
                  ),
                ],
              ),
              _DemoSection(
                title: '过滤配置',
                description: '演示时长、文件大小、查询拦截器与 clear* 清空配置方法',
                children: [
                  _DemoActionTile(
                    icon: Icons.timer_outlined,
                    title: '视频时长过滤（3-60 秒）',
                    subtitle:
                        'minDuration + maxDuration + filterZeroDuration(true)',
                    onTap: _chooseFilteredVideos,
                  ),
                  _DemoActionTile(
                    icon: Icons.photo_size_select_large_outlined,
                    title: '图片大小过滤（大于 100KB）',
                    subtitle: 'minFileSizeBytes',
                    onTap: _chooseLargeImages,
                  ),
                  _DemoActionTile(
                    icon: Icons.filter_alt_outlined,
                    title: '查询拦截器（隐藏 GIF 与截图）',
                    subtitle: 'queryInterceptor，返回 false 的资源不展示',
                    onTap: _chooseWithQueryInterceptor,
                  ),
                  _DemoActionTile(
                    icon: Icons.cleaning_services_outlined,
                    title: '清空配置方法',
                    subtitle: 'clearMinDuration + clearMaxDuration + clearMinFileSizeBytes + clearSelectionInterceptor + clearQueryInterceptor + clearOnPermissionDenied',
                    onTap: _chooseWithClearedConfig,
                  ),
                ],
              ),
              _DemoSection(
                title: '拦截与权限',
                description: '演示 selectionInterceptor 与权限异常态自定义配置',
                children: [
                  _DemoActionTile(
                    icon: Icons.block_outlined,
                    title: '选择拦截器',
                    subtitle: '禁止选择音频 + 基于 selectedItems 限制最多 3 项',
                    onTap: _chooseWithSelectionInterceptor,
                  ),
                  _DemoActionTile(
                    icon: Icons.security_outlined,
                    title: '权限异常自定义配置',
                    subtitle: 'onPermissionDenied + enableOpenSettingsAction + enableManageLimitedAction + deniedTitle + deniedDescription',
                    onTap: _chooseWithPermissionConfig,
                  ),
                ],
              ),
              _DemoSection(
                title: '视频播放',
                description: '演示 MediaSelector.openVideo 网络视频与本地文件播放',
                children: [
                  _DemoActionTile(
                    icon: Icons.play_circle_outline,
                    title: '播放网络示例视频',
                    subtitle: 'MediaSelector.openVideo(url: ...)',
                    onTap: _openNetworkVideo,
                  ),
                  _DemoActionTile(
                    icon: Icons.video_file_outlined,
                    title: '选择本地视频并播放',
                    subtitle:
                        'chooseVideo + item.file() + openVideo(file: ...)',
                    onTap: _pickAndPlayLocalVideo,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildResultHeader(context),
              if (_lastItems.isNotEmpty) ...[
                const SizedBox(height: 12),
                ..._lastItems.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _MediaResultTile(
                      key: ValueKey<String>('${item.type.name}-${item.id}'),
                      item: item,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// 示例分组容器。
class _DemoSection extends StatelessWidget {
  /// 创建示例分组容器。
  const _DemoSection({
    required this.title,
    required this.description,
    required this.children,
  });

  /// 分组标题。
  final String title;

  /// 分组说明。
  final String description;

  /// 分组内的示例操作列表。
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// 单个示例操作按钮。
class _DemoActionTile extends StatelessWidget {
  /// 创建示例操作按钮。
  const _DemoActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  /// 左侧图标。
  final IconData icon;

  /// 操作标题。
  final String title;

  /// 操作说明，通常展示用到的链式配置方法。
  final String subtitle;

  /// 点击回调。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      onTap: onTap,
      leading: CircleAvatar(radius: 18, child: Icon(icon, size: 18)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right, size: 20),
    );
  }
}

/// 单个媒体选择结果的详细信息卡片。
class _MediaResultTile extends StatefulWidget {
  /// 创建媒体结果卡片。
  const _MediaResultTile({super.key, required this.item});

  /// 待展示的媒体项。
  final PickerMediaItem item;

  @override
  State<_MediaResultTile> createState() => _MediaResultTileState();
}

/// 媒体结果卡片状态。
class _MediaResultTileState extends State<_MediaResultTile> {
  /// 缩略图读取 Future，仅初始化时创建一次，避免重建重复请求。
  late final Future<Uint8List?> _thumbnailFuture;

  /// 底层文件读取 Future，用于展示真实文件路径。
  late final Future<File?> _fileFuture;

  @override
  void initState() {
    super.initState();
    _thumbnailFuture = widget.item.thumbnailData(
      size: const ThumbnailSize.square(120),
      quality: 80,
    );
    _fileFuture = widget.item.file();
  }

  /// 构建缩略图区域。
  Widget _buildThumbnail() {
    return SizedBox(
      width: 64,
      height: 64,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: FutureBuilder<Uint8List?>(
          future: _thumbnailFuture,
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data != null && data.isNotEmpty) {
              return Image.memory(data, fit: BoxFit.cover);
            }
            return ColoredBox(
              color: const Color(0xFFF2F2F2),
              child: Icon(
                _mediaTypeIcon(widget.item.type),
                color: Colors.black45,
              ),
            );
          },
        ),
      ),
    );
  }

  /// 构建底层文件路径展示区域。
  Widget _buildFilePath() {
    return FutureBuilder<File?>(
      future: _fileFuture,
      builder: (context, snapshot) {
        final String path;
        if (snapshot.connectionState != ConnectionState.done) {
          path = '读取中...';
        } else if (snapshot.hasError) {
          path = '读取失败：${snapshot.error}';
        } else {
          path = snapshot.data?.path ?? '不可用';
        }
        return Text(
          '文件路径：$path',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final source = item.isFromFileSystem ? '文件系统' : '相册';
    final detailLines = <String>[
      '类型：${_mediaTypeLabel(item.type)} · 来源：$source',
      '显示尺寸：${item.displayWidth}x${item.displayHeight}（编码 ${item.encodedWidth}x${item.encodedHeight}，旋转 ${item.orientation}°）',
      if (item.duration > Duration.zero) '时长：${_formatDuration(item.duration)}',
      '大小：${_formatFileSize(item.fileSizeBytes)}',
      '创建：${_formatDateTime(item.createDateTime)} · 修改：${_formatDateTime(item.modifiedDateTime)}',
      'ID：${item.id}',
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildThumbnail(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title.isEmpty ? item.id : item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  ...detailLines.map(
                    (line) => Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(line, style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  _buildFilePath(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 将媒体类型转换为中文展示文案。
String _mediaTypeLabel(PickerMediaType type) {
  switch (type) {
    case PickerMediaType.image:
      return '图片';
    case PickerMediaType.video:
      return '视频';
    case PickerMediaType.audio:
      return '音频';
  }
}

/// 将媒体类型转换为对应图标。
IconData _mediaTypeIcon(PickerMediaType type) {
  switch (type) {
    case PickerMediaType.image:
      return Icons.image_outlined;
    case PickerMediaType.video:
      return Icons.videocam_outlined;
    case PickerMediaType.audio:
      return Icons.audiotrack_outlined;
  }
}

/// 将权限状态转换为中文展示文案。
String _permissionStateLabel(PickerPermissionState state) {
  switch (state) {
    case PickerPermissionState.authorized:
      return '已授权';
    case PickerPermissionState.limited:
      return '有限授权';
    case PickerPermissionState.denied:
      return '已拒绝';
    case PickerPermissionState.restricted:
      return '受限';
  }
}

/// 将字节数格式化为可读文本。
String _formatFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) {
    return '大小未知';
  }
  if (bytes < 1024) {
    return '$bytes B';
  }
  final kb = bytes / 1024;
  if (kb < 1024) {
    return '${kb.toStringAsFixed(1)} KB';
  }
  return '${(kb / 1024).toStringAsFixed(2)} MB';
}

/// 将时长格式化为 mm:ss 或 hh:mm:ss。
String _formatDuration(Duration duration) {
  final totalSeconds = duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  if (hours > 0) {
    return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
  }
  return '${twoDigits(minutes)}:${twoDigits(seconds)}';
}

/// 将时间格式化为 yyyy-MM-dd HH:mm。
String _formatDateTime(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${value.year}-${twoDigits(value.month)}-${twoDigits(value.day)} '
      '${twoDigits(value.hour)}:${twoDigits(value.minute)}';
}
