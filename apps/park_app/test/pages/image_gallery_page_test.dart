import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/ui/pages/image_gallery_page.dart';

import '../support/harness.dart';

List<ComicPage> _pages(int n) => <ComicPage>[
      for (int i = 1; i <= n; i++)
        ComicPage(url: 'synthetic://p$i', width: 800, height: 1200),
    ];

void main() {
  testWidgets('看图模式：逐张横向翻页，计数与回调跟着走', (WidgetTester tester) async {
    useTallSurface(tester);
    final List<int> changes = <int>[];
    await pumpParkPage(
      tester,
      ImageGalleryPage(
        title: '图集',
        pages: _pages(4),
        initialIndex: 0,
        onIndexChanged: changes.add,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('gallery-counter')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('gallery-counter'))).data,
      '1 / 4',
    );

    // 横向翻到第二张（用 fling 越过 PageView 的翻页阈值）
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1200);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('gallery-counter'))).data,
      '2 / 4',
    );
    expect(changes, contains(1));
  });

  testWidgets('看图模式：点缩略图跳页、单击隐藏/显示控件、保存回调带当前页', (WidgetTester tester) async {
    useTallSurface(tester);
    final List<int> saved = <int>[];
    await pumpParkPage(
      tester,
      ImageGalleryPage(
        title: '图集',
        pages: _pages(5),
        initialIndex: 2,
        onSave: saved.add,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('gallery-counter'))).data,
      '3 / 5',
    );

    // 点第 1 张缩略图
    await tester.tap(find.byKey(const ValueKey<String>('gallery-thumb-0')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('gallery-counter'))).data,
      '1 / 5',
    );

    // 保存当前页
    await tester.tap(find.byTooltip('保存'));
    await tester.pumpAndSettle();
    expect(saved, <int>[0]);

    // 单击画面隐藏控件，再单击恢复
    await tester.tap(find.byKey(const ValueKey<String>('gallery-page-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('gallery-counter')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('gallery-page-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('gallery-counter')), findsOneWidget);
  });

  testWidgets('看图模式：空列表不崩', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      const ImageGalleryPage(title: '空图集', pages: <ComicPage>[]),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 / 0'), findsOneWidget);
  });
}
