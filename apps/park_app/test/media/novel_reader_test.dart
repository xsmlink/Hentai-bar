import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/media/novel/novel_models.dart';
import 'package:park_app/ui/pages/reader_novel_page.dart';
import 'package:park_app/ui/widgets/media_page_indicator.dart';

import 'media_harness.dart';

String novelText({int paragraphs = 120}) => List<String>.generate(
      paragraphs,
      (int i) =>
          '第 $i 段。夜色落在港口的时候，雾从水面上慢慢升起来，远处的灯一盏一盏亮起。',
    ).join('\n');

NovelChapter chapterOf(String text) =>
    NovelChapter(id: 'ch-1', title: '第 1 章 潮汐线', text: text);

/// 记录一次进度回调。
class ProgressLog {
  final List<int> offsets = <int>[];
  final List<int> pages = <int>[];

  void call(NovelChapter chapter, int charOffset, int pageIndex) {
    offsets.add(charOffset);
    pages.add(pageIndex);
  }
}

void main() {
  testWidgets('小说阅读器：分页渲染并显示页号', (WidgetTester tester) async {
    final String text = novelText();
    final ProgressLog log = ProgressLog();

    await pumpMediaPage(
      tester,
      NovelReaderPage(chapter: chapterOf(text), onProgress: log.call),
    );

    expect(find.text('第 1 章 潮汐线'), findsOneWidget);
    final MediaPageIndicator indicator =
        tester.widget<MediaPageIndicator>(find.byType(MediaPageIndicator));
    expect(indicator.label, contains('/'));
    expect(log.offsets.first, 0);
  });

  testWidgets('小说阅读器：点下一页推进 charOffset', (WidgetTester tester) async {
    final ProgressLog log = ProgressLog();

    await pumpMediaPage(
      tester,
      NovelReaderPage(chapter: chapterOf(novelText()), onProgress: log.call),
    );

    final String firstLabel =
        tester.widget<MediaPageIndicator>(find.byType(MediaPageIndicator)).label;

    await tester.tap(find.text('下一页'));
    await tester.pumpAndSettle();

    final String secondLabel =
        tester.widget<MediaPageIndicator>(find.byType(MediaPageIndicator)).label;
    expect(secondLabel, isNot(firstLabel));
    expect(log.offsets.last, greaterThan(0));
  });

  testWidgets('小说阅读器：改字号后 charOffset 不丢', (WidgetTester tester) async {
    final ProgressLog log = ProgressLog();

    await pumpMediaPage(
      tester,
      NovelReaderPage(
        chapter: chapterOf(novelText()),
        typography: const NovelTypography(fontSize: 16, lineHeight: 1.6),
        onProgress: log.call,
      ),
    );

    await tester.tap(find.text('下一页'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一页'));
    await tester.pumpAndSettle();
    final int offsetBefore = log.offsets.last;
    expect(offsetBefore, greaterThan(0));

    await tester.tap(find.byTooltip('字号与行距'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('字号加一'));
    await tester.pumpAndSettle();
    // 关掉面板，回到正文。
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(log.offsets.last, offsetBefore,
        reason: '改字号重排后仍停在原来的 charOffset');
    final MediaPageIndicator indicator =
        tester.widget<MediaPageIndicator>(find.byType(MediaPageIndicator));
    expect(indicator.detail, '17 号字');
  });

  testWidgets('小说阅读器：三档翻页（仿真 / 滚动 / 无动画）', (WidgetTester tester) async {
    final String text = novelText();

    await pumpMediaPage(
      tester,
      NovelReaderPage(
        chapter: chapterOf(text),
        pageTurn: NovelPageTurn.simulation,
      ),
    );
    expect(find.byType(AnimatedSwitcher), findsOneWidget);

    await pumpMediaPage(
      tester,
      NovelReaderPage(
        chapter: chapterOf(text),
        pageTurn: NovelPageTurn.none,
      ),
    );
    expect(find.byType(AnimatedSwitcher), findsNothing);

    await pumpMediaPage(
      tester,
      NovelReaderPage(
        chapter: chapterOf(text),
        pageTurn: NovelPageTurn.scroll,
      ),
    );
    expect(find.text('滚动模式'), findsOneWidget);
    expect(find.textContaining('第 0 段'), findsOneWidget);
  });

  testWidgets('小说阅读器：目录抽屉可跳章', (WidgetTester tester) async {
    final String text = novelText(paragraphs: 20);
    final NovelChapter second =
        NovelChapter(id: 'ch-2', title: '第 2 章 潮汐线', text: text);
    NovelChapter? selected;

    await pumpMediaPage(
      tester,
      NovelReaderPage(
        chapter: chapterOf(text),
        chapters: <NovelChapter>[chapterOf(text), second],
        onChapterSelected: (NovelChapter chapter) => selected = chapter,
      ),
    );

    await tester.tap(find.byTooltip('目录'));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);

    await tester.tap(find.text('第 2 章 潮汐线'));
    await tester.pumpAndSettle();

    expect(selected?.id, 'ch-2');
  });
}
