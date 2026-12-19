import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

/// 播放器手势动作枚举
/// - none: 无手势
/// - seek: 水平拖拽快进/快退
/// - brightness: 左侧垂直拖拽调节亮度
/// - volume: 右侧垂直拖拽调节音量
enum _VodGestureAction { none, seek, brightness, volume }

/// VOD 视频播放器页面
///
/// 支持功能：
/// - 视频播放/暂停/重播
/// - 进度条拖拽与手势快进/快退
/// - 倍速播放（0.5x ~ 2.0x）
/// - 亮度/音量手势调节
/// - 全屏/竖屏切换
/// - AirPlay/Chromecast 投屏
/// - 播放完成自动显示控制栏

class ViewVideoPage extends StatefulWidget {
  /// 视频标题
  final String title;

  /// 视频播放地址（网络 URL）
  ///
  /// 当同时提供了 [file] 时，优先播放本地文件。
  final String url;

  /// 本地视频文件
  ///
  /// 传入后直接播放本地文件，[url] 可不填或作为回退来源。
  final File? file;

  const ViewVideoPage({
    super.key,
    required this.url,
    required this.title,
    this.file,
  });

  static final route = "/ViewVideoPage";

  @override
  State<ViewVideoPage> createState() => _ViewVideoPageState();
}

/// VOD 播放器页面状态
///
/// 管理视频播放生命周期、手势交互、控制栏显隐等。
class _ViewVideoPageState extends State<ViewVideoPage> {
  // ==================== 常量 ====================
  /// 可选倍速列表
  static const List<double> _playbackSpeedOptions = [0.5, 1.0, 1.25, 1.5, 2.0];

  /// 控制栏自动隐藏延迟
  static const Duration _overlayAutoHideDuration = Duration(seconds: 5);

  // ==================== 控制器 ====================
  /// 视频控制器
  VideoPlayerController? _controller;

  /// 控制栏自动隐藏定时器
  Timer? _controlsHideTimer;

  // ==================== 播放状态 ====================
  /// 是否正在初始化中（显示加载）
  bool _isInitializing = true;

  /// 当前是否全屏横屏模式
  bool _isFullScreen = false;

  /// 是否正在拖拽进度条
  bool _isDraggingProgress = false;

  /// 是否显示控制栏
  bool _showControls = true;

  /// 上一次记录的播放状态（用于检测变化）
  bool _wasPlaying = false;

  /// 上一次记录的完成状态
  bool _wasCompleted = false;

  // ==================== 手势与拖拽 ====================
  /// 进度条拖拽时的目标毫秒值
  double _dragProgressMs = 0;

  /// 当前倍速
  double _playbackSpeed = 1.0;

  /// 当前音量（0.0 ~ 1.0）
  double _volume = 1.0;

  /// 当前亮度（0.0 ~ 1.0）
  double _brightness = 1.0;

  /// 水平手势拖拽时的当前进度（毫秒）
  double _dragSeekCurrentMs = 0;

  /// 水平手势拖拽开始时的进度（毫秒）
  double _dragSeekStartMs = 0;

  /// 进度条拖拽开始时的进度（毫秒）
  double _dragProgressStartMs = 0;

  // ==================== 并发控制 ====================
  /// 内容初始化序号，用于丢弃过期的异步回调
  int _contentInitializationSerial = 0;

  // ==================== UI 状态 ====================
  /// 错误提示消息
  String? _errorMessage;

  /// 手势覆盖层显示的文本
  String? _gestureLabel;

  /// 手势覆盖层显示的图标
  IconData? _gestureIcon;

  /// 当前手势动作类型
  _VodGestureAction _gestureAction = _VodGestureAction.none;

  // ==================== 计算属性 ====================
  /// 本地视频文件
  File? get _localFile => widget.file;

  /// 视频 URL 是否有效
  bool get _hasValidUrl => widget.url.trim().isNotEmpty;

  /// 是否存在可播放来源（本地文件优先，其次为网络 URL）
  bool get _hasPlayableSource => _localFile != null || _hasValidUrl;

  /// 当前播放来源描述，用于日志与调试
  String get _sourceDescription {
    final file = _localFile;
    if (file != null) {
      return 'file://${file.path}';
    }
    return widget.url.trim();
  }

  /// 页面标题（优先使用传入标题，空则使用本地化默认值）
  String get _pageTitle {
    final title = widget.title.trim();
    return title.isEmpty ? "" : title;
  }

  /// 手势覆盖层对齐方式
  Alignment get _gestureOverlayAlignment {
    return Alignment.center;
  }

  /// 手势覆盖层进度条/亮度/音量的当前级别值
  /// - seek 和 none 时返回 null（不显示进度条）
  /// - brightness 时返回亮度值
  /// - volume 时返回音量值
  double? get _gestureOverlayLevel {
    switch (_gestureAction) {
      case _VodGestureAction.brightness:
        return _brightness;
      case _VodGestureAction.volume:
        return _volume;
      case _VodGestureAction.seek:
      case _VodGestureAction.none:
        return null;
    }
  }

  // ==================== 生命周期 ====================

  @override
  void initState() {
    super.initState();
    // 初始化视频播放器
    _initializePlayer();
  }

  /// 当 widget 参数发生变化时重新初始化播放器
  @override
  void didUpdateWidget(covariant ViewVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldFile = oldWidget.file;
    final newFile = widget.file;
    final fileChanged =
        (oldFile == null) != (newFile == null) ||
        (oldFile != null && newFile != null && oldFile.path != newFile.path);
    if (oldWidget.url != widget.url || fileChanged) {
      _initializePlayer();
    }
  }

  /// 判断视频是否已播放完成
  /// 判定条件：已初始化、时长有效、当前位置接近结尾（容差 300ms）、且未在播放中
  bool _isPlaybackCompleted(VideoPlayerValue value) {
    return value.isInitialized &&
        value.duration > Duration.zero &&
        value.position >= value.duration - const Duration(milliseconds: 300) &&
        !value.isPlaying;
  }

  /// 同步播放状态变化，控制控制栏的显隐行为
  /// - 播放完成时：固定显示控制栏
  /// - 开始播放时：启动自动隐藏定时器
  /// - 暂停时：取消定时器并显示控制栏
  void _syncPlaybackState(VideoPlayerValue value) {
    final isPlaying = value.isPlaying;
    final isCompleted = _isPlaybackCompleted(value);

    if (isCompleted != _wasCompleted) {
      _wasCompleted = isCompleted;
      if (isCompleted) {
        _controlsHideTimer?.cancel();
        setState(() {
          _showControls = true;
        });
        return;
      }
    }

    if (isPlaying != _wasPlaying) {
      _wasPlaying = isPlaying;
      if (isPlaying) {
        _startControlsHideTimer();
      } else {
        _controlsHideTimer?.cancel();
        setState(() {
          _showControls = true;
        });
      }
    }
  }

  /// 安全释放指定的或当前的控制器
  /// 先移除监听器，再清理引用，最后 dispose
  Future<void> _disposeControllers({VideoPlayerController? controller}) async {
    final ctrl = controller ?? _controller;
    ctrl?.removeListener(_handleControllerChanged);
    if (identical(_controller, ctrl)) {
      _controller = null;
    }
    await ctrl?.dispose();
  }

  // ==================== 控制器监听回调 ====================

  /// 内容控制器值变化回调
  void _handleControllerChanged() {
    final controller = _controller;
    if (!mounted || controller == null || _controller != controller) {
      return;
    }

    final value = controller.value;
    if (value.hasError) {
      debugPrint(
        '[ViewVideoPage][playerError] source=$_sourceDescription '
        'errorDescription=${value.errorDescription}',
      );
      // 播放出错后固定显示控制栏，保证顶部返回按钮始终可见
      _controlsHideTimer?.cancel();
      if (!_showControls) {
        setState(() {
          _showControls = true;
        });
      }
    }
    _syncPlaybackState(value);
  }

  // ==================== 播放器初始化 ====================

  /// 把播放器底层错误翻译成用户能看懂的提示。
  ///
  /// 鸿蒙 AVPlayer 没有软解回退，素材单边超过 4096 像素时硬解会直接拒绝，
  /// 表现为 5400106 / VID_DEC_ERR，此时重试没有意义，需要明确告知原因。
  String _describePlayerError(Object error) {
    final text = error.toString();
    final isUnsupportedCodec =
        text.contains('VID_DEC_ERR') ||
        text.contains('5400106') ||
        text.contains('Unsupported Format');
    if (isUnsupportedCodec) {
      return "该视频分辨率过高或编码格式不受支持，当前设备无法播放";
    }
    return "视频加载失败，请重试";
  }

  /// 初始化或重新初始化播放器
  /// 流程：清理旧控制器 -> 创建新控制器 -> 初始化 -> 播放
  /// 使用 [_contentInitializationSerial] 防止过期回调污染状态
  Future<void> _initializePlayer() async {
    _controlsHideTimer?.cancel();
    final contentInitializationSerial = ++_contentInitializationSerial;
    final previousController = _controller;
    previousController?.removeListener(_handleControllerChanged);

    if (!_hasPlayableSource) {
      await _disposeControllers(controller: previousController);
      if (!mounted) {
        return;
      }
      setState(() {
        _controller = null;
        _isInitializing = false;
        _isDraggingProgress = false;
        _errorMessage = "视频地址无效";
        _showControls = true;
      });
      return;
    }

    final localFile = _localFile;
    final playUrl = widget.url.trim();
    if (mounted) {
      setState(() {
        _controller = null;
        _isInitializing = true;
        _isDraggingProgress = false;
        _errorMessage = null;
        _showControls = true;
        _gestureAction = _VodGestureAction.none;
        _gestureLabel = null;
        _gestureIcon = null;
      });
    }

    await _disposeControllers(controller: previousController);

    VideoPlayerController? controller;
    try {
      if (localFile != null) {
        controller = VideoPlayerController.file(localFile);
      } else {
        controller = VideoPlayerController.networkUrl(Uri.parse(playUrl));
      }
      await controller.initialize();
      controller.addListener(_handleControllerChanged);
      await controller.setLooping(false);
      await controller.setPlaybackSpeed(_playbackSpeed);
      await controller.setVolume(_volume);
      await controller.play();

      if (!mounted ||
          contentInitializationSerial != _contentInitializationSerial) {
        controller.removeListener(_handleControllerChanged);
        await controller.dispose();
        return;
      }

      debugPrint(
        '[ViewVideoPage][initializePlayer.ok] source=$_sourceDescription '
        'duration=${controller.value.duration} '
        'size=${controller.value.size}',
      );
      final ready = controller;
      setState(() {
        _controller = ready;
        _wasPlaying = ready.value.isPlaying;
        _wasCompleted = _isPlaybackCompleted(ready.value);
        _isInitializing = false;
      });
      _showControlsTemporarily();
    } catch (e, s) {
      debugPrint(
        '[ViewVideoPage][initializePlayer.fail] source=$_sourceDescription error=$e',
      );
      debugPrint('[ViewVideoPage][initializePlayer.fail] stack=$s');
      if (!mounted ||
          contentInitializationSerial != _contentInitializationSerial) {
        controller?.removeListener(_handleControllerChanged);
        await controller?.dispose();
        return;
      }

      controller?.removeListener(_handleControllerChanged);
      await controller?.dispose();

      setState(() {
        _controller = null;
        _isInitializing = false;
        _isDraggingProgress = false;
        _errorMessage = _describePlayerError(e);
        _showControls = true;
      });
    }
  }

  // ==================== 控制栏显隐 ====================

  /// 启动控制栏自动隐藏定时器
  /// 仅在播放中、控制栏已显示、无手势操作时启动
  void _startControlsHideTimer() {
    final controller = _controller;
    if (controller == null ||
        !_showControls ||
        _isDraggingProgress ||
        _gestureAction != _VodGestureAction.none ||
        !controller.value.isPlaying ||
        _isPlaybackCompleted(controller.value)) {
      return;
    }

    _controlsHideTimer?.cancel();
    _controlsHideTimer = Timer(_overlayAutoHideDuration, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _showControls = false;
      });
    });
  }

  /// 临时显示控制栏，并启动自动隐藏
  void _showControlsTemporarily() {
    if (!mounted) {
      return;
    }
    setState(() {
      _showControls = true;
    });
    _startControlsHideTimer();
  }

  // ==================== 播放控制 ====================

  /// 返回处理：全屏时先退出全屏，否则退出页面
  ///
  /// 供顶部返回按钮与错误视图的返回按钮共用，
  /// 保证加载中/播放失败/全屏等任何状态下都有明确的返回路径
  Future<void> _handleBack() async {
    if (_isFullScreen) {
      await _setFullScreen(false);
      return;
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).maybePop();
  }

  /// 处理视频区域点击事件
  /// 切换控制栏显隐，手势操作中不响应
  void _handleSurfaceTap() {
    if (_gestureAction != _VodGestureAction.none || _isDraggingProgress) {
      return;
    }

    if (_showControls) {
      _controlsHideTimer?.cancel();
      setState(() {
        _showControls = false;
      });
      return;
    }

    _showControlsTemporarily();
  }

  /// 切换播放/暂停状态
  /// 播放完成时触发重播
  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (_isPlaybackCompleted(controller.value)) {
      await _replay();
      return;
    }

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _showControls = true;
    });

    if (controller.value.isPlaying) {
      _startControlsHideTimer();
    } else {
      _controlsHideTimer?.cancel();
    }
  }

  /// 重新播放视频（从头开始）
  Future<void> _replay() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    await controller.seekTo(Duration.zero);
    await controller.play();

    if (!mounted) {
      return;
    }

    setState(() {
      _showControls = true;
    });
    _startControlsHideTimer();
  }

  /// 跳转到指定毫秒位置
  Future<void> _seekToRelativePosition(
    double milliseconds, {
    double? fromMilliseconds,
  }) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final totalMs = controller.value.duration.inMilliseconds.toDouble();
    if (totalMs <= 0) {
      return;
    }

    final safeMs = milliseconds.clamp(0, totalMs).toDouble();

    await controller.seekTo(Duration(milliseconds: safeMs.round()));

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  /// 更新倍速播放
  Future<void> _updatePlaybackSpeed(double speed) async {
    setState(() {
      _playbackSpeed = speed;
      _showControls = true;
    });

    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      await controller.setPlaybackSpeed(speed);
    }

    _startControlsHideTimer();
  }

  // ==================== 音量与亮度 ====================

  /// 应用音量变化到控制器，并更新手势覆盖层
  Future<void> _applyVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0).toDouble();

    setState(() {
      _volume = clamped;
      _gestureIcon = clamped <= 0
          ? Icons.volume_off_rounded
          : Icons.volume_up_rounded;
      _gestureLabel = "音量 ${(clamped * 100).round()}%";
    });

    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      await controller.setVolume(clamped);
    }
  }

  /// 应用亮度变化，并更新手势覆盖层
  Future<void> _applyBrightness(double brightness) async {
    final clamped = brightness.clamp(0.0, 1.0).toDouble();

    setState(() {
      _brightness = clamped;
      _gestureIcon = Icons.brightness_6_rounded;
      _gestureLabel = "亮度 ${(clamped * 100).round()}%";
    });
  }

  // ==================== 手势处理 ====================

  /// 水平拖拽开始：启动快进/快退手势
  void _handleHorizontalDragStart(DragStartDetails details) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    _controlsHideTimer?.cancel();
    final positionMs = controller.value.position.inMilliseconds.toDouble();
    setState(() {
      _gestureAction = _VodGestureAction.seek;
      _dragSeekStartMs = positionMs;
      _dragSeekCurrentMs = positionMs;
      _gestureIcon = Icons.fast_forward_rounded;
      _gestureLabel = "定位到 ${_formatDuration(controller.value.position)}";
      _showControls = true;
    });
  }

  /// 水平拖拽更新：根据拖拽距离计算目标进度并更新手势覆盖层
  void _handleHorizontalDragUpdate(DragUpdateDetails details, double width) {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _gestureAction != _VodGestureAction.seek) {
      return;
    }

    final totalMs = controller.value.duration.inMilliseconds.toDouble();
    if (totalMs <= 0 || width <= 0) {
      return;
    }

    final deltaMs = (details.primaryDelta ?? 0) / width * totalMs;
    final nextMs = (_dragSeekCurrentMs + deltaMs).clamp(0, totalMs).toDouble();
    final isForward = nextMs >= _dragSeekStartMs;

    setState(() {
      _dragSeekCurrentMs = nextMs;
      _gestureIcon = isForward
          ? Icons.fast_forward_rounded
          : Icons.fast_rewind_rounded;
      _gestureLabel = isForward
          ? "快进 ${_formatDuration(Duration(milliseconds: nextMs.round()))}"
          : "快退 ${_formatDuration(Duration(milliseconds: nextMs.round()))}";
    });
  }

  /// 水平拖拽结束：执行实际 seek 操作
  Future<void> _handleHorizontalDragEnd() async {
    if (_gestureAction != _VodGestureAction.seek) {
      return;
    }

    final targetMs = _dragSeekCurrentMs;
    setState(() {
      _gestureAction = _VodGestureAction.none;
      _gestureIcon = null;
      _gestureLabel = null;
    });

    await _seekToRelativePosition(targetMs, fromMilliseconds: _dragSeekStartMs);
    _startControlsHideTimer();
  }

  /// 垂直拖拽开始：左侧调节亮度，右侧调节音量
  void _handleVerticalDragStart(DragStartDetails details, double width) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    _controlsHideTimer?.cancel();
    final action = details.localPosition.dx < width / 2
        ? _VodGestureAction.brightness
        : _VodGestureAction.volume;

    setState(() {
      _gestureAction = action;
      _showControls = true;
      _gestureIcon = action == _VodGestureAction.brightness
          ? Icons.brightness_6_rounded
          : (_volume <= 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded);
      _gestureLabel = action == _VodGestureAction.brightness
          ? "亮度 ${(_brightness * 100).round()}%"
          : "音量 ${(_volume * 100).round()}%";
    });
  }

  /// 垂直拖拽更新：根据拖拽方向调节亮度或音量
  Future<void> _handleVerticalDragUpdate(
    DragUpdateDetails details,
    double height,
  ) async {
    if (height <= 0) {
      return;
    }

    final delta = (details.primaryDelta ?? 0) / height;
    if (_gestureAction == _VodGestureAction.brightness) {
      await _applyBrightness(_brightness - delta);
    } else if (_gestureAction == _VodGestureAction.volume) {
      await _applyVolume(_volume - delta);
    }
  }

  /// 垂直拖拽结束：清理手势状态并恢复控制栏自动隐藏
  void _handleVerticalDragEnd() {
    if (_gestureAction != _VodGestureAction.brightness &&
        _gestureAction != _VodGestureAction.volume) {
      return;
    }

    setState(() {
      _gestureAction = _VodGestureAction.none;
      _gestureIcon = null;
      _gestureLabel = null;
    });
    _startControlsHideTimer();
  }

  // ==================== 屏幕方向 ====================

  /// 切换全屏/竖屏模式
  ///
  /// 系统 UI/方向设置调用失败时也会同步 [_isFullScreen] 状态，
  /// 避免状态卡在全屏导致 PopScope 拒绝返回、页面无法退出
  Future<void> _setFullScreen(bool enable) async {
    if (_isFullScreen == enable) {
      return;
    }

    try {
      if (enable) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        await SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        await SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    } catch (e) {
      debugPrint('[ViewVideoPage][setFullScreen.fail] enable=$enable error=$e');
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isFullScreen = enable;
      _showControls = true;
    });
    _startControlsHideTimer();
  }

  // ==================== 工具方法 ====================

  /// 格式化时长为 mm:ss 或 hh:mm:ss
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

  /// 亮度遮罩层不透明度（亮度越低，遮罩越暗）
  double get _brightnessMaskOpacity => (1 - _brightness) * 0.72;

  // ==================== 生命周期收尾 ====================

  /// 释放所有资源：定时器、控制器监听器、屏幕方向恢复
  @override
  void dispose() {
    _controlsHideTimer?.cancel();
    _controller?.removeListener(_handleControllerChanged);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    _controller?.dispose();
    super.dispose();
  }

  // ==================== 构建 UI ====================

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    // 加载中、初始化失败或播放出错时，播放器内容区没有可交互的返回入口，
    // 此时必须固定显示顶部返回栏，避免用户被卡在页面里
    final playerUnavailable =
        _errorMessage != null ||
        controller == null ||
        controller.value.hasError;
    final showTopBar = _showControls || playerUnavailable;

    return PopScope(
      canPop: !_isFullScreen,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || !_isFullScreen) {
          return;
        }
        await _setFullScreen(false);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [_buildBody(controller), if (showTopBar) _buildTopBar()],
        ),
      ),
    );
  }

  /// 构建顶部操作栏（返回按钮、标题、全屏退出）
  ///
  /// 独立于播放器内容层渲染在最上方，
  /// 错误视图/加载视图/正常播放下均可见，保证任何状态都能返回
  Widget _buildTopBar() {
    return Positioned(
      top: _isFullScreen ? 16 : 0,
      left: 16,
      right: 16,
      child: SafeArea(
        top: !_isFullScreen,
        bottom: false,
        left: false,
        right: false,
        child: SizedBox(
          height: 40,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: _PlayerActionButton(
                  icon: Icons.arrow_back_rounded,
                  onPressed: _handleBack,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 56),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _pageTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (_isFullScreen)
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PlayerActionButton(
                        icon: Icons.fullscreen_exit_rounded,
                        onPressed: () => _setFullScreen(false),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建播放器主体区域
  ///
  /// 根据当前状态显示：
  /// - 错误视图（URL 无效或加载失败）
  /// - 加载视图（初始化中）
  /// - 视频播放层 + 控制层叠加
  Widget _buildBody(VideoPlayerController? controller) {
    return Center(
      child: _errorMessage != null
          ? _ErrorView(message: _errorMessage!, onRetry: _initializePlayer)
          : controller == null
          ? const _LoadingView()
          : ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: controller,
              builder: (context, value, child) {
                final hasError = value.hasError;
                final isReady = value.isInitialized;
                final isLoading =
                    _isInitializing || !isReady || value.isBuffering;
                final isCompleted = _isPlaybackCompleted(value);
                final showReplayButton = isCompleted;
                final shouldShowBottomControls =
                    _showControls &&
                    isReady &&
                    !showReplayButton &&
                    (value.isPlaying ||
                        _isDraggingProgress ||
                        _gestureAction == _VodGestureAction.seek);

                if (hasError) {
                  final description = value.errorDescription?.trim() ?? '';
                  return _ErrorView(
                    message: description.isEmpty
                        ? "视频播放失败，请重试"
                        : _describePlayerError(description),
                    onRetry: _initializePlayer,
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final height = constraints.maxHeight;

                    return Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _handleSurfaceTap,
                            onHorizontalDragStart: isReady
                                ? _handleHorizontalDragStart
                                : null,
                            onHorizontalDragUpdate: isReady
                                ? (details) => _handleHorizontalDragUpdate(
                                    details,
                                    width,
                                  )
                                : null,
                            onHorizontalDragEnd: isReady
                                ? (_) => _handleHorizontalDragEnd()
                                : null,
                            onVerticalDragStart: isReady
                                ? (details) =>
                                      _handleVerticalDragStart(details, width)
                                : null,
                            onVerticalDragUpdate: isReady
                                ? (details) =>
                                      _handleVerticalDragUpdate(details, height)
                                : null,
                            onVerticalDragEnd: isReady
                                ? (_) => _handleVerticalDragEnd()
                                : null,
                            child: ColoredBox(
                              color: Colors.black,
                              child: isReady
                                  ? Center(
                                      child: _isFullScreen
                                          ? FittedBox(
                                              fit: BoxFit.contain,
                                              child: SizedBox(
                                                width: value.size.width,
                                                height: value.size.height,
                                                child: VideoPlayer(controller),
                                              ),
                                            )
                                          : AspectRatio(
                                              aspectRatio:
                                                  value.aspectRatio == 0
                                                  ? 16 / 9
                                                  : value.aspectRatio,
                                              child: VideoPlayer(controller),
                                            ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        if (_brightness < 0.999)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: ColoredBox(
                                color: Colors.black.withValues(
                                  alpha: _brightnessMaskOpacity,
                                ),
                              ),
                            ),
                          ),
                        if (isLoading) const _LoadingView(),
                        if (isReady && !isLoading && showReplayButton)
                          Center(
                            child: _CenterActionButton(
                              icon: Icons.replay_rounded,
                              label: "重新播放",
                              onTap: _replay,
                            ),
                          )
                        else if (isReady && !isLoading && !value.isPlaying)
                          Center(
                            child: _CenterActionButton(
                              icon: Icons.play_arrow_rounded,
                              label: "继续播放",
                              onTap: _togglePlayPause,
                            ),
                          ),
                        if (_gestureAction != _VodGestureAction.none &&
                            _gestureLabel != null &&
                            _gestureIcon != null)
                          Align(
                            alignment: _gestureOverlayAlignment,
                            child: _GestureOverlay(
                              icon: _gestureIcon!,
                              label: _gestureLabel!,
                              level: _gestureOverlayLevel,
                              compact:
                                  _gestureAction ==
                                      _VodGestureAction.brightness ||
                                  _gestureAction == _VodGestureAction.volume,
                            ),
                          ),
                        if (shouldShowBottomControls)
                          Positioned(
                            left: _isFullScreen ? 20 : 12,
                            right: _isFullScreen ? 20 : 12,
                            bottom: _isFullScreen ? 20 : 24,
                            child: _buildControls(value),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
    );
  }

  /// 构建底部控制栏
  ///
  /// 包含：播放/暂停按钮、当前/总时长、进度条、倍速、刷新、全屏切换
  /// 窄屏时自动切换为上下两行的紧凑布局
  Widget _buildControls(VideoPlayerValue value) {
    final total = value.duration;
    final position = value.position > total ? total : value.position;
    final progressMs = _isDraggingProgress
        ? _dragProgressMs
        : position.inMilliseconds.toDouble();
    final totalMs = total.inMilliseconds.toDouble();
    final canSeek = totalMs > 0;
    final displayedPosition = Duration(
      milliseconds: progressMs.clamp(0, totalMs <= 0 ? 0 : totalMs).round(),
    );
    final isCompleted = _isPlaybackCompleted(value);
    final playPauseButton = _buildBottomControlButton(
      icon: isCompleted
          ? Icons.replay_rounded
          : (value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
      onPressed: isCompleted ? _replay : _togglePlayPause,
    );
    final refreshButton = _buildBottomControlButton(
      icon: Icons.refresh_rounded,
      onPressed: _initializePlayer,
    );
    final fullscreenButton = _buildBottomControlButton(
      icon: _isFullScreen
          ? Icons.fullscreen_exit_rounded
          : Icons.fullscreen_rounded,
      onPressed: () => _setFullScreen(!_isFullScreen),
    );
    final speedButton = PopupMenuButton<double>(
      initialValue: _playbackSpeed,
      tooltip: "倍速播放",
      onSelected: _updatePlaybackSpeed,
      color: const Color(0xFF1F1F1F),
      itemBuilder: (context) {
        return _playbackSpeedOptions
            .map(
              (speed) => PopupMenuItem<double>(
                value: speed,
                child: Text(
                  '${speed}x',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            )
            .toList();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          '${_playbackSpeed}x',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    final trailingButtons = <Widget>[
      speedButton,
      refreshButton,
      if (!_isFullScreen) fullscreenButton,
    ];
    final progressSlider = Expanded(
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 3,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
        ),
        child: Slider(
          value: totalMs > 0 ? progressMs.clamp(0, totalMs) : 0,
          min: 0,
          max: totalMs > 0 ? totalMs : 1,
          activeColor: Colors.white,
          inactiveColor: Colors.white24,
          onChangeStart: canSeek
              ? (value) {
                  _controlsHideTimer?.cancel();
                  setState(() {
                    _isDraggingProgress = true;
                    _dragProgressStartMs = position.inMilliseconds.toDouble();
                    _dragProgressMs = value;
                    _showControls = true;
                  });
                }
              : null,
          onChanged: canSeek
              ? (value) {
                  setState(() {
                    _isDraggingProgress = true;
                    _dragProgressMs = value;
                  });
                }
              : null,
          onChangeEnd: canSeek
              ? (value) async {
                  setState(() {
                    _isDraggingProgress = false;
                    _dragProgressMs = value;
                  });
                  await _seekToRelativePosition(
                    value,
                    fromMilliseconds: _dragProgressStartMs,
                  );
                  _startControlsHideTimer();
                }
              : null,
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 640;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.58),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 6 : 8,
              vertical: isCompact ? 6 : 8,
            ),
            child: isCompact
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          playPauseButton,
                          Text(
                            _formatDuration(displayedPosition),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                            ),
                          ),
                          progressSlider,
                          Text(
                            _formatDuration(total),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: trailingButtons,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      playPauseButton,
                      Text(
                        _formatDuration(displayedPosition),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      progressSlider,
                      Text(
                        _formatDuration(total),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      ...trailingButtons,
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildBottomControlButton({
    required IconData icon,
    required Future<void> Function() onPressed,
  }) {
    return IconButton(
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: Icon(icon, color: Colors.white, size: 22),
    );
  }
}

/// 加载中占位视图（CircularProgressIndicator + 文字）
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.28),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: Colors.white),
          const SizedBox(height: 12),
          Text("视频加载中...", style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}

/// 错误视图（错误图标 + 消息 + 重试按钮）
class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 56,
            color: Colors.white70,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text("重试播放"),
          ),
        ],
      ),
    );
  }
}

/// 中央大按钮（重播 / 继续播放）
/// 圆形半透明背景，用于播放完成或暂停时的中央操作入口
class _CenterActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Future<void> Function() onTap;

  const _CenterActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.62),
          shape: BoxShape.circle,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: Colors.white),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// 手势操作覆盖层
///
/// 在水平/垂直手势操作时居中显示，提示当前操作和数值：
/// - [compact] 为 true 时显示竖条进度指示器（用于亮度/音量）
/// - [compact] 为 false 时只显示图标和文字（用于快进/快退）
class _GestureOverlay extends StatelessWidget {
  final IconData icon;
  final String label;
  final double? level;
  final bool compact;

  const _GestureOverlay({
    required this.icon,
    required this.label,
    this.level,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = compact
        ? (screenWidth * 0.32).clamp(96.0, 132.0)
        : (screenWidth * 0.6).clamp(120.0, 220.0);
    final safeLevel = level?.clamp(0.0, 1.0).toDouble();

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 18,
          vertical: compact ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(16),
        ),
        child: compact
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24, color: Colors.white),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 10,
                    height: 86,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(color: Colors.white24),
                          FractionallySizedBox(
                            alignment: Alignment.bottomCenter,
                            heightFactor: safeLevel ?? 0,
                            child: Container(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 28, color: Colors.white),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// 播放器顶部操作按钮（返回、全屏切换、投屏等）
/// 统一圆角半透明背景样式
class _PlayerActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _PlayerActionButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.46),
        minimumSize: const Size(40, 40),
      ),
      icon: Icon(icon, color: Colors.white),
    );
  }
}
