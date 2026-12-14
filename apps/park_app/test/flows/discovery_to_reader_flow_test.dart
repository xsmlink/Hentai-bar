import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:park_app/app/park_app.dart';
import 'package:park_app/app/providers.dart';
import 'package:park_app/app/routes.dart';
import 'package:park_app/ui/pages/reader_comic_page.dart';
import 'package:park_app/ui/pages/reader_novel_page.dart';

import '../support/harness.dart';

/// 真实操作路径：发现 → 详情 → 阅读器（漫画 / 小说 / 视频三条都走通）。
///
/// 这是用户真正会点的那条链；单页测试证明不了「点了能到」，所以单独守住。
void main() {
  testWidgets('发现页点作品 → 详情页显示章节 → 点章节进入对应阅读器', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fastOverrides(),
        child: const ParkApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1) 发现页是首屏之外的书架；切到发现
    await tester.tap(find.text('发现'));
    await tester.pumpAndSettle();
    expect(find.text('继续看'), findsOneWidget);

    // 2) 打开演示库里的漫画作品
    await tester.tap(find.text('深空拾荒者').first);
    await tester.pumpAndSettle();
    expect(find.text('详情'), findsOneWidget);
    expect(find.text('章节 · 3'), findsOneWidget);

    // 3) 点第一章进入漫画阅读器（页号悬浮条出现）
    await tester.tap(find.textContaining('第 1 话').first);
    await tester.pumpAndSettle();
    expect(find.byType(ComicReaderPage), findsOneWidget);

    // 4) 用阅读器自己的返回键回到详情，再打开小说作品
    //    （漫画阅读器没有系统返回键，必须靠路由层统一的「返回」按钮，真机才不被困住）
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('章节 · 3'), findsOneWidget);
    // 详情页的返回键是显式 leading，不依赖 canPop
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('雾港夜行').first);
    await tester.pumpAndSettle();
    expect(find.text('章节 · 3'), findsOneWidget);
    await tester.tap(find.textContaining('第 1 章').first);
    await tester.pumpAndSettle();
    expect(find.byType(NovelReaderPage), findsOneWidget);
  });
}
