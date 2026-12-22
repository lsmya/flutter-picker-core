import 'dart:io';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_picker_core/flutter_picker_core.dart';
import 'package:photo_manager/photo_manager.dart';

import '../controller/picker_controller.dart';
import '../data/picker_data_source.dart';

/// 选择器主页面。
class PickerPage extends StatefulWidget {
  /// 创建选择器页面。
  const PickerPage({super.key, required this.config});

  /// 当前页面使用的选择器配置。
  final PickerConfig config;

  @override
  State<PickerPage> createState() => _PickerPageState();
}

/// 选择器页面状态。
class _PickerPageState extends State<PickerPage> {
  late final PickerController _controller;
  late final ScrollController _scrollController;
  late final _ThumbnailMemoryCache _thumbnailMemoryCache;

  @override
  void initState() {
    super.initState();
    _controller = PickerController(config: widget.config);
    _scrollController = ScrollController()..addListener(_handleScroll);
    _thumbnailMemoryCache = _ThumbnailMemoryCache(
      maxEntries: widget.config.uiConfig.thumbnailCacheMaxEntries,
    );
    _controller.initialize();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    _thumbnailMemoryCache.clear();
    _controller.dispose();
    super.dispose();
  }

  /// 监听滚动位置并触发分页加载。
  void _handleScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 600) {
      _controller.loadMore();
    }
  }

  /// 处理媒体点击。
  ///
  /// 若控制器返回了提示文案，则使用 `SnackBar` 呈现；
  /// 若本次点击已完成选择流程，则直接关闭页面并返回结果。
  Future<void> _onMediaTap(PickerMediaItem media) async {
    final result = await _controller.onMediaTap(media);
    if (!mounted) {
      return;
    }
    if (result.message != null && result.message!.isNotEmpty) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message!)));
    }
    if (result.completed && result.result != null) {
      Navigator.of(context).pop(result.result);
    }
  }

  /// 打开图片或视频的预览页面。
  Future<void> _openMediaPreview(PickerMediaItem media) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (previewContext) => _MediaPreviewPage(
          media: media,
          controller: _controller,
          thumbnailMemoryCache: _thumbnailMemoryCache,
          onToggleSelection: () => _onMediaTap(media),
          onConfirmSelection: () => _confirmFromPreview(previewContext),
          maxSelectionCount: widget.config.selectionConfig.maxSelectionCount,
        ),
      ),
    );
  }

  /// 确认当前多选结果并关闭页面。
  Future<void> _confirm() async {
    final navigator = Navigator.of(context);
    final result = await _controller.confirmSelection();
    if (result.completed && result.result != null) {
      navigator.pop(result.result);
    }
  }

  /// 在预览页确认当前多选结果，并连带关闭预览页与选择页。
  Future<void> _confirmFromPreview(BuildContext previewContext) async {
    final previewNavigator = Navigator.of(previewContext);
    final rootNavigator = Navigator.of(context);
    final result = await _controller.confirmSelection();
    if (result.completed && result.result != null) {
      previewNavigator.pop();
      rootNavigator.pop(result.result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: _buildAppBar(context),
          body: _buildBody(context),
          bottomNavigationBar: _controller.isMultipleMode
              ? _buildBottomBar(context)
              : null,
        );
      },
    );
  }

  /// 构建顶部导航栏。
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final albumName =
        _controller.currentAlbum?.name ?? widget.config.uiConfig.title;
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 48,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
      ),
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      titleSpacing: 12,
      leadingWidth: 72,
      leading: Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('取消'),
        ),
      ),
      title: Center(
        child: TextButton(
          onPressed: _controller.hasAlbums
              ? _controller.toggleAlbumPanel
              : null,
          style: TextButton.styleFrom(
            foregroundColor: Colors.black87,
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    albumName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Icon(
                _controller.isAlbumPanelVisible
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                size: 18,
              ),
            ],
          ),
        ),
      ),
      centerTitle: true,
      actions: <Widget>[
        if (_controller.isMultipleMode)
          TextButton(
            onPressed: _controller.canConfirm ? _confirm : null,
            child: Text(
              '完成${_controller.selectedCount > 0 ? '(${_controller.selectedCount})' : ''}',
            ),
          )
        else
          const SizedBox(width: 72),
      ],
    );
  }

  /// 构建页面主体。
  ///
  /// 主体会根据当前控制器状态展示：
  /// - 初始化加载态；
  /// - 权限异常态；
  /// - 空态；
  /// - 媒体网格列表。
  Widget _buildBody(BuildContext context) {
    if (_controller.isInitializing && !_controller.hasPermission) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_controller.hasPermission) {
      return _PermissionStateView(
        permissionResult: _controller.permissionResult,
        config: widget.config.permissionConfig,
        onRetry: _controller.retryPermission,
        onOpenSettings: _controller.permissionResult?.canOpenSettings == true
            ? _controller.openSettings
            : null,
        onManageLimited: _controller.permissionResult?.canManageLimited == true
            ? _controller.manageLimitedAccess
            : null,
      );
    }

    if (_controller.isInitializing && _controller.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_controller.hasAlbums || _controller.items.isEmpty) {
      return Stack(
        children: <Widget>[
          const _EmptyStateView(
            title: '暂无可显示的媒体',
            description: '试试切换相册，或调整过滤条件后重试',
          ),
          if (_controller.isAlbumPanelVisible) _buildAlbumPanel(context),
        ],
      );
    }

    // 折叠屏完全展开时屏幕宽度接近翻倍，列数同步翻倍以保持缩略图尺寸；
    // 非折叠设备沿用配置值。须在 build 阶段读取，折叠状态变化时本页随之重建。
    final configuredCrossAxisCount = widget.config.uiConfig.crossAxisCount;
    final crossAxisCount = FoldableHelper.isFullyOpen(context)
        ? configuredCrossAxisCount * 2
        : configuredCrossAxisCount;

    return Stack(
      children: <Widget>[
        RefreshIndicator(
          onRefresh: _controller.retryPermission,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gridSpacing = widget.config.uiConfig.gridSpacing;
              final totalHorizontalPadding = gridSpacing * 2;
              final totalItemSpacing = gridSpacing * (crossAxisCount - 1);
              final tileExtent =
                  (constraints.maxWidth -
                      totalHorizontalPadding -
                      totalItemSpacing) /
                  crossAxisCount;
              final thumbnailPixelSize = _calculateThumbnailPixelSize(
                context,
                logicalExtent: tileExtent,
                extraBuffer: 16,
                min: 180,
                max: 320,
              );

              return GridView.builder(
                controller: _scrollController,
                padding: EdgeInsets.all(gridSpacing),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: gridSpacing,
                  crossAxisSpacing: gridSpacing,
                ),
                itemCount:
                    _controller.items.length +
                    (_controller.isLoadingMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= _controller.items.length) {
                    return const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    );
                  }
                  final item = _controller.items[index];
                  return _MediaGridTile(
                    key: ValueKey<String>('media_tile_${item.id}'),
                    media: item,
                    thumbnailMemoryCache: _thumbnailMemoryCache,
                    thumbnailPixelSize: thumbnailPixelSize,
                    selectedIndex: _controller.selectedIndex(item),
                    showSelectionIndicator: _controller.isMultipleMode,
                    disabledByMask: _controller.isItemDisabledByMask(item),
                    onTap: () => _onMediaTap(item),
                    onPreviewTap: _controller.isMultipleMode && !item.isAudio
                        ? () => _openMediaPreview(item)
                        : null,
                  );
                },
              );
            },
          ),
        ),
        if (_controller.isAlbumPanelVisible) _buildAlbumPanel(context),
      ],
    );
  }

  /// 构建底部操作栏。
  Widget _buildBottomBar(BuildContext context) {
    return _PickerSelectionBottomBar(
      selectedCount: _controller.selectedCount,
      maxSelectionCount: widget.config.selectionConfig.maxSelectionCount,
      canConfirm: _controller.canConfirm,
      onConfirm: _confirm,
    );
  }

  /// 构建相册切换面板。
  Widget _buildAlbumPanel(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _controller.toggleAlbumPanel,
        child: Container(
          color: Colors.black26,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () {},
            child: Container(
              constraints: BoxConstraints(
                maxHeight: widget.config.uiConfig.albumPanelMaxHeight,
              ),
              color: Colors.white,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: _controller.albums.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final album = _controller.albums[index];
                  if (album.isFilePicker) {
                    return _buildFilePickerAlbumTile(context, album);
                  }
                  final isCurrent = album.id == _controller.currentAlbum?.id;
                  return ListTile(
                    onTap: () => _controller.selectAlbum(album),
                    leading: _AlbumCover(
                      asset: album.cover,
                      thumbnailMemoryCache: _thumbnailMemoryCache,
                    ),
                    title: Text(
                      album.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text('${album.count} 项'),
                    trailing: isCurrent
                        ? const Icon(
                            Icons.check_circle,
                            color: Color(0xFF07C160),
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建虚拟“从我的 iPhone 中选择”相册条目。
  Widget _buildFilePickerAlbumTile(BuildContext context, PickerAlbum album) {
    return ListTile(
      onTap: _pickFromDeviceFiles,
      leading: const _FilePickerAlbumLeading(),
      title: Text(album.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: const Text('从文件 App 选取'),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFFB0B0B0)),
    );
  }

  /// 触发 iOS 文件 App 选取流程。
  Future<void> _pickFromDeviceFiles() async {
    _controller.hideAlbumPanel();

    final result = await _controller.pickFromDeviceFiles();
    if (!mounted) {
      return;
    }
    if (result.completed && result.result != null) {
      Navigator.of(context).pop(result.result);
    }
  }
}

/// 网格中的单个媒体卡片。
class _MediaGridTile extends StatelessWidget {
  /// 创建媒体网格项。
  const _MediaGridTile({
    super.key,
    required this.media,
    required this.thumbnailMemoryCache,
    required this.thumbnailPixelSize,
    required this.onTap,
    this.onPreviewTap,
    this.selectedIndex,
    this.showSelectionIndicator = true,
    this.disabledByMask = false,
  });

  /// 当前媒体项。
  final PickerMediaItem media;

  /// 页面级缩略图内存缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  /// 当前网格项使用的缩略图像素尺寸。
  final int thumbnailPixelSize;

  /// 点击回调。
  final VoidCallback onTap;

  /// 预览点击回调。
  final VoidCallback? onPreviewTap;

  /// 当前媒体的已选序号，未选中时为 `null`。
  final int? selectedIndex;

  /// 是否显示右上角选择标记。
  final bool showSelectionIndicator;

  /// 是否因为达到上限而显示禁选蒙层。
  final bool disabledByMask;

  @override
  Widget build(BuildContext context) {
    final selected = selectedIndex != null;
    final usesPreviewTap = showSelectionIndicator && onPreviewTap != null;
    final contentTap = usesPreviewTap
        ? onPreviewTap
        : (disabledByMask ? null : onTap);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(onTap: contentTap, child: _buildContent()),
          ),
        ),
        if (media.isVideo)
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: _VideoDurationBadge(
              durationText: _formatDuration(media.duration),
            ),
          ),
        if (selected)
          const Positioned.fill(
            child: IgnorePointer(child: _SelectedOverlay()),
          ),
        if (showSelectionIndicator)
          Positioned(
            top: 2,
            right: 2,
            child: _SelectionIndicatorButton(
              selected: selected,
              selectedIndex: selectedIndex,
              onTap: disabledByMask ? null : onTap,
            ),
          ),
        if (disabledByMask)
          const Positioned.fill(
            child: IgnorePointer(child: _DisabledOverlay()),
          ),
      ],
    );
  }

  /// 构建媒体主体内容。
  ///
  /// 音频使用纯样式卡片展示；
  /// 图片和视频使用缩略图展示。
  Widget _buildContent() {
    if (media.isAudio) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF545B77), Color(0xFF2A2E3B)],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.audiotrack, color: Colors.white, size: 26),
            const SizedBox(height: 6),
            Text(
              media.title.isEmpty ? '未命名音频' : media.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              _formatDuration(media.duration),
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      );
    }

    return _ThumbnailShell(
      child: media.assetEntity != null
          ? _AssetThumbnail(
              asset: media.assetEntity!,
              thumbnailMemoryCache: thumbnailMemoryCache,
              size: ThumbnailSize.square(thumbnailPixelSize),
            )
          : const _ThumbnailPlaceholder(),
    );
  }

  /// 将时长格式化为 `mm:ss` 或 `hh:mm:ss` 文本。
  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    final hours = duration.inHours;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}

/// 右上角选中标记的点击区域。
class _SelectionIndicatorButton extends StatelessWidget {
  /// 创建选中标记点击区域。
  const _SelectionIndicatorButton({
    required this.selected,
    required this.selectedIndex,
    this.onTap,
    this.previewStyle = false,
  });

  /// 当前媒体是否已选中。
  final bool selected;

  /// 当前媒体的选中序号。
  final int? selectedIndex;

  /// 点击回调。
  final VoidCallback? onTap;

  /// 是否使用预览页样式。
  final bool previewStyle;

  @override
  Widget build(BuildContext context) {
    final buttonSize = previewStyle ? 40.0 : 32.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: buttonSize,
        height: buttonSize,
        decoration: previewStyle
            ? BoxDecoration(
                color: Colors.black38,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white10),
              )
            : null,
        child: Center(
          child: _SelectionIndicator(
            selected: selected,
            selectedIndex: selectedIndex,
            previewStyle: previewStyle,
          ),
        ),
      ),
    );
  }
}

/// 视频左下角时长角标。
class _VideoDurationBadge extends StatelessWidget {
  /// 创建视频时长角标。
  const _VideoDurationBadge({required this.durationText});

  /// 已格式化的视频时长文本。
  final String durationText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Icon(Icons.videocam, size: 14, color: Colors.white),
        const SizedBox(width: 2),
        Text(
          durationText,
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ],
    );
  }
}

/// 右上角选中标记。
class _SelectionIndicator extends StatelessWidget {
  /// 创建右上角选中标记。
  const _SelectionIndicator({
    required this.selected,
    required this.selectedIndex,
    this.previewStyle = false,
  });

  /// 当前媒体是否已选中。
  final bool selected;

  /// 当前媒体的选中序号。
  final int? selectedIndex;

  /// 是否使用预览页样式。
  final bool previewStyle;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? const Color(0xFF07C160)
            : (previewStyle ? Colors.transparent : Colors.black26),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? const Color(0xFF07C160)
              : (previewStyle
                    ? Colors.white.withValues(alpha: 0.92)
                    : Colors.white),
          width: previewStyle ? 1.8 : 1.5,
        ),
      ),
      child: selected
          ? Text(
              '$selectedIndex',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}

/// 已选中时的蒙层和描边。
class _SelectedOverlay extends StatelessWidget {
  /// 创建已选中蒙层。
  const _SelectedOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(decoration: BoxDecoration(color: Colors.black45));
  }
}

/// 达到上限时的禁选蒙层。
class _DisabledOverlay extends StatelessWidget {
  /// 创建禁选蒙层。
  const _DisabledOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black38,
      alignment: Alignment.center,
      child: const Icon(Icons.block, color: Colors.white70),
    );
  }
}

/// 相册封面组件。
class _AlbumCover extends StatelessWidget {
  /// 创建相册封面组件。
  const _AlbumCover({required this.thumbnailMemoryCache, this.asset});

  static const double _coverExtent = 52;

  /// 相册封面资源。
  final AssetEntity? asset;

  /// 页面级缩略图内存缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  @override
  Widget build(BuildContext context) {
    final coverPixelSize = _calculateThumbnailPixelSize(
      context,
      logicalExtent: _coverExtent,
      min: 104,
      max: 180,
    );
    return _ThumbnailShell(
      width: _coverExtent,
      height: _coverExtent,
      borderRadius: BorderRadius.circular(6),
      child: asset == null
          ? const _ThumbnailPlaceholder(icon: Icons.photo_library_outlined)
          : _AssetThumbnail(
              asset: asset!,
              thumbnailMemoryCache: thumbnailMemoryCache,
              size: ThumbnailSize.square(coverPixelSize),
            ),
    );
  }
}

/// 虚拟“从我的 iPhone 中选择”条目的前置图标。
class _FilePickerAlbumLeading extends StatelessWidget {
  /// 创建文件选取条目前置图标。
  const _FilePickerAlbumLeading();

  static const double _extent = 52;

  @override
  Widget build(BuildContext context) {
    return _ThumbnailShell(
      width: _extent,
      height: _extent,
      borderRadius: BorderRadius.circular(6),
      child: const _ThumbnailPlaceholder(icon: Icons.folder_open_outlined),
    );
  }
}

/// 统一的缩略图外壳，负责背景色、圆角和尺寸约束。
class _ThumbnailShell extends StatelessWidget {
  /// 创建缩略图外壳。
  const _ThumbnailShell({
    required this.child,
    this.width,
    this.height,
    this.borderRadius,
  });

  /// 外壳内部内容。
  final Widget child;

  /// 可选宽度。
  final double? width;

  /// 可选高度。
  final double? height;

  /// 可选圆角。
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final content = ColoredBox(
      color: const Color(0xFFF0F0F0),
      child: SizedBox(width: width, height: height, child: child),
    );
    if (borderRadius == null) {
      return content;
    }
    return ClipRRect(borderRadius: borderRadius!, child: content);
  }
}

/// 统一的缩略图占位态。
class _ThumbnailPlaceholder extends StatelessWidget {
  /// 创建缩略图占位态。
  const _ThumbnailPlaceholder({this.icon = Icons.image_outlined});

  /// 占位图标。
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(child: Icon(icon, color: const Color(0xFFB0B0B0)));
  }
}

int _calculateThumbnailPixelSize(
  BuildContext context, {
  required double logicalExtent,
  required int min,
  required int max,
  int extraBuffer = 0,
}) {
  final devicePixelRatio = MediaQuery.of(context).devicePixelRatio;
  final rawSize = (logicalExtent * devicePixelRatio).ceil() + extraBuffer;
  return rawSize.clamp(min, max).toInt();
}

/// 图片或视频的大图预览页面。
class _MediaPreviewPage extends StatelessWidget {
  /// 创建大图预览页面。
  const _MediaPreviewPage({
    required this.media,
    required this.controller,
    required this.thumbnailMemoryCache,
    required this.onToggleSelection,
    required this.onConfirmSelection,
    required this.maxSelectionCount,
  });

  /// 当前预览的媒体。
  final PickerMediaItem media;

  /// 选择器控制器。
  final PickerController controller;

  /// 页面级缩略图缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  /// 切换选中状态的回调。
  final Future<void> Function() onToggleSelection;

  /// 确认当前选择结果的回调。
  final VoidCallback onConfirmSelection;

  /// 最大可选数量。
  final int maxSelectionCount;

  @override
  Widget build(BuildContext context) {
    final title = media.title.isEmpty
        ? (media.isVideo ? '视频预览' : '图片预览')
        : media.title;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final selectedIndex = controller.selectedIndex(media);
        final disabledByMask = controller.isItemDisabledByMask(media);
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            surfaceTintColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
            systemOverlayStyle: SystemUiOverlayStyle(
              statusBarColor: Colors.black,
              statusBarIconBrightness: Brightness.light,
            ),
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white),
            ),
            actions: <Widget>[
              if (controller.isMultipleMode && !media.isAudio)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _SelectionIndicatorButton(
                    selected: selectedIndex != null,
                    selectedIndex: selectedIndex,
                    onTap: disabledByMask ? null : onToggleSelection,
                    previewStyle: true,
                  ),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: media.isVideo
                ? _VideoPreviewBody(
                    media: media,
                    thumbnailMemoryCache: thumbnailMemoryCache,
                  )
                : _ImagePreviewBody(
                    media: media,
                    thumbnailMemoryCache: thumbnailMemoryCache,
                  ),
          ),
          bottomNavigationBar: controller.isMultipleMode
              ? _PickerSelectionBottomBar(
                  selectedCount: controller.selectedCount,
                  maxSelectionCount: maxSelectionCount,
                  canConfirm: controller.canConfirm,
                  onConfirm: onConfirmSelection,
                  previewStyle: true,
                )
              : null,
        );
      },
    );
  }
}

/// 选择器底部操作栏。
class _PickerSelectionBottomBar extends StatelessWidget {
  /// 创建底部操作栏。
  const _PickerSelectionBottomBar({
    required this.selectedCount,
    required this.maxSelectionCount,
    required this.canConfirm,
    required this.onConfirm,
    this.previewStyle = false,
  });

  /// 当前已选数量。
  final int selectedCount;

  /// 最大可选数量。
  final int maxSelectionCount;

  /// 当前是否可点击完成。
  final bool canConfirm;

  /// 点击完成回调。
  final VoidCallback onConfirm;

  /// 是否使用预览页样式。
  final bool previewStyle;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = previewStyle
        ? const Color(0xCC111111)
        : Colors.white;
    final borderColor = previewStyle
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFEAEAEA);
    final textColor = previewStyle
        ? Colors.white.withValues(alpha: 0.92)
        : const Color(0xFF5F6368);
    final disabledButtonColor = previewStyle
        ? const Color(0x80349B63)
        : const Color(0xFFB6E8CA);

    return SafeArea(
      child: Container(
        height: kBottomNavigationBarHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '已选择 $selectedCount/$maxSelectionCount',
                style: TextStyle(color: textColor, fontSize: 14),
              ),
            ),
            FilledButton(
              onPressed: canConfirm ? onConfirm : null,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF07C160),
                disabledBackgroundColor: disabledButtonColor,
                minimumSize: const Size(96, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(previewStyle ? 6 : 20),
                ),
                elevation: 0,
              ),
              child: const Text('完成'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 图片预览主体。
class _ImagePreviewBody extends StatefulWidget {
  /// 创建图片预览主体。
  const _ImagePreviewBody({
    required this.media,
    required this.thumbnailMemoryCache,
  });

  /// 当前预览的图片媒体。
  final PickerMediaItem media;

  /// 页面级缩略图缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  @override
  State<_ImagePreviewBody> createState() => _ImagePreviewBodyState();
}

class _ImagePreviewBodyState extends State<_ImagePreviewBody> {
  late final Future<File?> _fileFuture;

  @override
  void initState() {
    super.initState();
    _fileFuture = widget.media.file();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File?>(
      future: _fileFuture,
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file != null) {
          return InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(child: Image.file(file, fit: BoxFit.contain)),
          );
        }

        return Center(
          child: widget.media.assetEntity != null
              ? _LargeAssetThumbnail(
                  asset: widget.media.assetEntity!,
                  thumbnailMemoryCache: widget.thumbnailMemoryCache,
                  fit: BoxFit.contain,
                )
              : const _ThumbnailShell(child: _ThumbnailPlaceholder()),
        );
      },
    );
  }
}

/// 视频预览主体。
class _VideoPreviewBody extends StatelessWidget {
  /// 创建视频预览主体。
  const _VideoPreviewBody({
    required this.media,
    required this.thumbnailMemoryCache,
  });

  /// 当前预览的视频媒体。
  final PickerMediaItem media;

  /// 页面级缩略图缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Center(
            child: media.assetEntity != null
                ? _LargeAssetThumbnail(
                    asset: media.assetEntity!,
                    thumbnailMemoryCache: thumbnailMemoryCache,
                    fit: BoxFit.contain,
                  )
                : const _ThumbnailShell(child: _ThumbnailPlaceholder()),
          ),
        ),
        Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              final file = await media.file();
              if (!context.mounted || file == null) {
                return;
              }
              MediaSelector.openVideo(
                context,
                url: null,
                file: file,
                videoName: media.title,
              );
            },
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black45,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 52,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 24,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  media.title.isEmpty ? '未命名视频' : media.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _MediaGridTile._formatDuration(media.duration),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 预览页使用的大尺寸资源图。
class _LargeAssetThumbnail extends StatefulWidget {
  /// 创建大尺寸资源图。
  const _LargeAssetThumbnail({
    required this.asset,
    required this.thumbnailMemoryCache,
    this.fit = BoxFit.contain,
  });

  /// 底层资源对象。
  final AssetEntity asset;

  /// 页面级缩略图缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  /// 图片适配方式。
  final BoxFit fit;

  @override
  State<_LargeAssetThumbnail> createState() => _LargeAssetThumbnailState();
}

class _LargeAssetThumbnailState extends State<_LargeAssetThumbnail> {
  Future<Uint8List?>? _thumbnailFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _thumbnailFuture ??= _createThumbnailFuture();
  }

  @override
  void didUpdateWidget(covariant _LargeAssetThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) {
      _thumbnailFuture = _createThumbnailFuture();
    }
  }

  Future<Uint8List?> _createThumbnailFuture() {
    final mediaSize = MediaQuery.sizeOf(context);
    final logicalExtent = mediaSize.width > mediaSize.height
        ? mediaSize.width
        : mediaSize.height;
    final previewPixelSize = _calculateThumbnailPixelSize(
      context,
      logicalExtent: logicalExtent,
      extraBuffer: 64,
      min: 720,
      max: 2048,
    );
    final size = ThumbnailSize.square(previewPixelSize);
    final cacheKey = '${widget.asset.id}_${size.width}x${size.height}_preview';
    return widget.thumbnailMemoryCache.resolve(
      cacheKey,
      () => widget.asset.thumbnailDataWithSize(size),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _thumbnailFuture,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) {
          return const _ThumbnailShell(child: _ThumbnailPlaceholder());
        }
        return Image.memory(data, fit: widget.fit, gaplessPlayback: true);
      },
    );
  }
}

/// 基于 `AssetEntity` 的缩略图组件。
class _AssetThumbnail extends StatefulWidget {
  /// 创建缩略图组件。
  const _AssetThumbnail({
    required this.asset,
    required this.thumbnailMemoryCache,
    required this.size,
  });

  /// 底层资源对象。
  final AssetEntity asset;

  /// 页面级缩略图内存缓存。
  final _ThumbnailMemoryCache thumbnailMemoryCache;

  /// 缩略图尺寸配置。
  final ThumbnailSize size;

  @override
  State<_AssetThumbnail> createState() => _AssetThumbnailState();
}

class _AssetThumbnailState extends State<_AssetThumbnail> {
  late Future<Uint8List?> _thumbnailFuture;

  @override
  void initState() {
    super.initState();
    _thumbnailFuture = _createThumbnailFuture();
  }

  @override
  void didUpdateWidget(covariant _AssetThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id ||
        oldWidget.size != widget.size) {
      _thumbnailFuture = _createThumbnailFuture();
    }
  }

  Future<Uint8List?> _createThumbnailFuture() {
    final cacheKey =
        '${widget.asset.id}_${widget.size.width}x${widget.size.height}';
    return widget.thumbnailMemoryCache.resolve(
      cacheKey,
      () => widget.asset.thumbnailDataWithSize(widget.size),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _thumbnailFuture,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) {
          return const _ThumbnailPlaceholder();
        }
        return Image.memory(data, fit: BoxFit.cover, gaplessPlayback: true);
      },
    );
  }
}

/// 带数量上限的缩略图内存缓存。
///
/// 这里缓存的是缩略图请求 `Future`，既能避免滚动回收后重复发起请求，
/// 也能让同一资源在并发构建时复用同一个异步结果。
class _ThumbnailMemoryCache {
  /// 创建缩略图内存缓存。
  _ThumbnailMemoryCache({required this.maxEntries});

  /// 最大缓存条目数。
  final int maxEntries;

  final LinkedHashMap<String, Future<Uint8List?>> _entries =
      LinkedHashMap<String, Future<Uint8List?>>();

  /// 读取缓存，未命中时使用 [loader] 创建并写入。
  Future<Uint8List?> resolve(String key, Future<Uint8List?> Function() loader) {
    final cached = _entries.remove(key);
    if (cached != null) {
      _entries[key] = cached;
      return cached;
    }

    final future = loader();
    _entries[key] = future;
    _trimIfNeeded();
    future.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        _entries.remove(key);
      },
    );
    return future;
  }

  void _trimIfNeeded() {
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  /// 清空当前缓存中的所有条目。
  void clear() {
    _entries.clear();
  }
}

/// 权限异常态视图。
class _PermissionStateView extends StatelessWidget {
  /// 创建权限异常态视图。
  const _PermissionStateView({
    required this.permissionResult,
    required this.config,
    required this.onRetry,
    this.onOpenSettings,
    this.onManageLimited,
  });

  /// 当前权限结果。
  final PickerPermissionResult? permissionResult;

  /// 权限文案配置。
  final PickerPermissionConfig config;

  /// 重新请求权限回调。
  final Future<void> Function() onRetry;

  /// 打开系统设置回调。
  final Future<void> Function()? onOpenSettings;

  /// 管理有限授权回调。
  final Future<void> Function()? onManageLimited;

  @override
  Widget build(BuildContext context) {
    final state = permissionResult?.state;
    final message = switch (state) {
      PickerPermissionState.limited => '当前为有限授权，可继续管理可见资源',
      PickerPermissionState.restricted => '系统当前限制访问媒体资源',
      PickerPermissionState.denied || null => config.deniedDescription,
      PickerPermissionState.authorized => config.deniedDescription,
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.lock_outline, size: 48, color: Color(0xFF9AA0A6)),
            const SizedBox(height: 16),
            Text(
              config.deniedTitle,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF5F6368), fontSize: 14),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: <Widget>[
                OutlinedButton(onPressed: onRetry, child: const Text('重新请求')),
                if (onOpenSettings != null)
                  FilledButton(
                    onPressed: onOpenSettings,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF07C160),
                    ),
                    child: const Text('前往设置'),
                  ),
                if (onManageLimited != null)
                  TextButton(
                    onPressed: onManageLimited,
                    child: const Text('管理有限授权'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 空数据状态视图。
class _EmptyStateView extends StatelessWidget {
  /// 创建空数据视图。
  const _EmptyStateView({required this.title, required this.description});

  /// 空态标题。
  final String title;

  /// 空态描述。
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(
              Icons.perm_media_outlined,
              size: 48,
              color: Color(0xFF9AA0A6),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF5F6368)),
            ),
          ],
        ),
      ),
    );
  }
}
