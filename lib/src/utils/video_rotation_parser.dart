import 'dart:io';
import 'dart:typed_data';

/// MP4/MOV 容器旋转角度解析器。
///
/// 流式实现：仅按需读取 box 头部与 tkhd/hdlr 字段窗口（几十字节），
/// 全程基于 [RandomAccessFile.seek] 定位，内存占用恒定，不整读文件，
/// 并对异常/损坏容器做了层数与数量双重上限防御。
class VideoRotationParser {
  VideoRotationParser._();

  /// 每层最多遍历的 box 数量。
  static const int _maxBoxesPerLevel = 64;

  /// box 树递归深度上限。
  static const int _maxDepth = 6;

  /// 视频轨的 handler_type。
  static const String _videoHandlerType = 'vide';

  /// 解析视频显示所需的顺时针旋转角度（0 / 90 / 180 / 270）。
  ///
  /// 依据 ISO 14496-12 tkhd 旋转矩阵推导；解析失败（文件不存在、
  /// 非常规容器、矩阵非 90 度倍数如翻转等）返回 `null`。
  static Future<int?> readRotationDegrees(File file) async {
    RandomAccessFile? raf;
    try {
      raf = await file.open();
      final fileSize = await raf.length();
      if (fileSize < 16) {
        return null;
      }
      return await _walk(raf, start: 0, end: fileSize, depth: 0);
    } catch (_) {
      return null;
    } finally {
      try {
        await raf?.close();
      } catch (_) {}
    }
  }

  /// 遍历 box 树，寻找视频轨的 tkhd 矩阵。
  static Future<int?> _walk(
    RandomAccessFile raf, {
    required int start,
    required int end,
    required int depth,
    _TrackScan? track,
  }) async {
    if (depth > _maxDepth) {
      return null;
    }
    var pos = start;
    var count = 0;
    while (pos + 8 <= end && count < _maxBoxesPerLevel) {
      count++;
      final box = await _readBoxHeader(raf, pos, end);
      if (box == null) {
        return null;
      }
      final (type, headerLen, size) = box;
      final bodyStart = pos + headerLen;
      final bodyEnd = pos + size;

      if (const {'moov', 'trak', 'mdia', 'minf', 'stbl'}.contains(type)) {
        // 进入 trak 时创建独立的轨扫描状态，tkhd 与 hdlr 在同一 trak 内配对
        final childTrack = type == 'trak' ? _TrackScan() : track;
        final found = await _walk(
          raf,
          start: bodyStart,
          end: bodyEnd,
          depth: depth + 1,
          track: childTrack,
        );
        if (found != null) {
          return found;
        }
      } else if (track != null && type == 'tkhd') {
        await track.readTkhd(raf, bodyStart, bodyEnd);
      } else if (track != null && type == 'hdlr') {
        await track.readHdlr(raf, bodyStart, bodyEnd);
        // trak 内 tkhd 先于 hdlr 出现，走到这里矩阵应已就绪
        if (track.isVideoTrack && track.matrix != null) {
          return _angleFromMatrix(track.matrix!);
        }
      }
      pos = bodyEnd;
    }
    return null;
  }

  /// 读取单个 box 头，返回 (类型, 头长度, box 总大小)。
  static Future<(String, int, int)?> _readBoxHeader(
    RandomAccessFile raf,
    int pos,
    int end,
  ) async {
    await raf.setPosition(pos);
    final header = await raf.read(8);
    if (header.length < 8) {
      return null;
    }
    final bd = ByteData.sublistView(header);
    var size = bd.getUint32(0);
    final typeBytes = header.sublist(4, 8);
    if (!typeBytes.every((c) => c >= 32 && c < 127)) {
      return null;
    }
    final type = String.fromCharCodes(typeBytes);
    var headerLen = 8;
    if (size == 1) {
      // 64 位大尺寸 box
      final ext = await raf.read(8);
      if (ext.length < 8) {
        return null;
      }
      size = ByteData.sublistView(ext).getUint64(0);
      headerLen = 16;
    } else if (size == 0) {
      // size 为 0 表示最后一个 box，延伸到文件末尾
      size = end - pos;
    }
    if (size < headerLen || pos + size > end) {
      return null;
    }
    return (type, headerLen, size);
  }

  /// 由 tkhd 旋转矩阵推导顺时针角度。
  static int? _angleFromMatrix(List<int> matrix) {
    final a = matrix[0] / 65536.0;
    final b = matrix[1] / 65536.0;
    final d = matrix[4] / 65536.0;
    if (a.abs() < 0.5 && b.abs() >= 0.5) {
      // 90 / 270：交换轴
      return b > 0 ? 90 : 270;
    }
    if (b.abs() < 0.5 && a.abs() >= 0.5) {
      if (a > 0 && d > 0) {
        return 0;
      }
      if (a < 0 && d < 0) {
        return 180;
      }
    }
    // 翻转等非标准矩阵，交由业务侧回退处理
    return null;
  }
}

/// 单个 trak 的扫描状态：tkhd 矩阵与 hdlr 轨类型配对。
class _TrackScan {
  /// tkhd 旋转矩阵（9 个 16.16 定点 int32）。
  List<int>? matrix;

  /// hdlr 声明的轨类型（'vide' / 'soun' 等）。
  String? handlerType;

  bool get isVideoTrack => handlerType == VideoRotationParser._videoHandlerType;

  /// 解析 tkhd body：先读 version，再按版本定位 36 字节矩阵。
  Future<void> readTkhd(
    RandomAccessFile raf,
    int bodyStart,
    int bodyEnd,
  ) async {
    if (matrix != null) {
      return;
    }
    await raf.setPosition(bodyStart);
    final versionByte = await raf.read(1);
    if (versionByte.isEmpty) {
      return;
    }
    final version = versionByte.first;
    // v0: 时间字段 20 字节；v1: 时间字段 32 字节；其后固定 16 字节保留/层/音量字段
    final matrixOffset = bodyStart + 4 + (version == 1 ? 32 : 20) + 16;
    if (matrixOffset + 36 > bodyEnd) {
      return;
    }
    await raf.setPosition(matrixOffset);
    final raw = await raf.read(36);
    if (raw.length < 36) {
      return;
    }
    final bd = ByteData.sublistView(raw);
    matrix = List<int>.generate(9, (i) => bd.getInt32(i * 4));
  }

  /// 解析 hdlr body 的 handler_type（version+flags 4 字节 + pre_defined 4 字节之后）。
  Future<void> readHdlr(
    RandomAccessFile raf,
    int bodyStart,
    int bodyEnd,
  ) async {
    if (handlerType != null || bodyStart + 12 > bodyEnd) {
      return;
    }
    await raf.setPosition(bodyStart + 8);
    final raw = await raf.read(4);
    if (raw.length < 4) {
      return;
    }
    handlerType = String.fromCharCodes(raw);
  }
}
