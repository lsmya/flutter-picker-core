import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foldable/foldable.dart';

final class FoldableHelper {
  /// 当前设备是否处于完全展开（大屏）形态。
  static bool isFullyOpen(BuildContext context) {
    if (Platform.isIOS) {
      final HingeStatus status = FoldableMediaQuery.statusOf(context);
      if (status == HingeStatus.fullyOpen) {
        // 完全展开
        return true;
      } else if (status == HingeStatus.partiallyOpen) {
        // 部分展开且角度大于90度
        final angle = DuoMediaQuery.angleOf(context) ?? 0;
        return angle > 90 ? true : false;
      }
      return false;
    } else if (Platform.isAndroid) {
      return _isUnfolded;
    } else {
      return _isUnfolded;
    }
  }

  /// 当前设备是否处于展开（大屏）形态。
  ///
  /// 判定标准：屏幕短边逻辑像素 ≥ 600。
  static bool get _isUnfolded {
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    return (v.physicalSize / v.devicePixelRatio).shortestSide >= 600;
  }
}
