import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_picker_core_example/main.dart';

/// 示例应用基础渲染测试。
void main() {
  testWidgets('首页展示全部示例分组与入口', (tester) async {
    await tester.pumpWidget(const PickerExampleApp());

    expect(find.text('flutter_picker_core 示例'), findsOneWidget);
    expect(find.text('单选入口'), findsOneWidget);
    expect(find.text('多选入口'), findsOneWidget);
    expect(find.text('布局与交互配置'), findsOneWidget);
    expect(find.text('过滤配置'), findsOneWidget);
    expect(find.text('拦截与权限'), findsOneWidget);
    expect(find.text('视频播放'), findsOneWidget);
    expect(find.text('单选图片'), findsOneWidget);
    expect(find.text('混合多选（图片 + 视频 + 音频）'), findsOneWidget);
    expect(find.text('清空配置方法'), findsOneWidget);
    expect(find.text('选择本地视频并播放'), findsOneWidget);
  });
}
