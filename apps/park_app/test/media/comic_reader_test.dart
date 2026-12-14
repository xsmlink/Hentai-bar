import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/media/comic/comic_models.dart';
import 'package:park_app/media/image/image_decoder.dart';
import 'package:park_app/media/image/image_slicer.dart';
import 'package:park_app/ui/pages/reader_comic_page.dart';
import 'package:park_app/ui/widgets/media_page_indicator.dart';
import 'package:park_app/ui/widgets/media_page_tile.dart';
import 'package:park_protocol/park_protocol.dart' show ComicPage;

import 'media_harness.dart';

ComicChapter buildChapter({int pageCount = 10}) {
  return ComicChapter(
    id: 'ch-1',
    title: '第 1 章 起雾',
    index: 1,
    pages: <ComicPage>[
      for (int i = 0; i < pageCount; i++)
        ComicPage(
          url: 'page-$i',
          width: 720,
          height: 1080,
          headers: <String, Object?>{'Referer': 'reader'},
        ),
    ],
  );
}

String indicatorLabel(WidgetTester tester) =>
    tester.widget<MediaPageIndicator>(find.byType(MediaPageIndicator)).label;

void main() {
  testWidgets('漫画阅读器：渲染页、页号条与首屏 ±2 预加载', (WidgetTester tester) async {
    final SyntheticImageDecoder decoder = SyntheticImageDecoder();
    final List<List<int>> windows = <List<int>>[];

    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(),
        decoder: decoder,
        onPreload: windows.add,
      ),
    );

    expect(find.text('第 1 章 起雾'), findsOneWidget);
    expect(indicatorLabel(tester), '1 / 10');
    expect(find.byType(MediaPageTile), findsWidgets);

    // 首屏预加载窗口就是 0..2（前后各 2 页）。
    expect(windows.first, <int>[0, 1, 2]);
    expect(decoder.requests.length, 3);
    expect(decoder.requests.first.headers?['Referer'], 'reader');
  });

  testWidgets('漫画阅读器：纵向滚动换页并扩展预加载窗口', (WidgetTester tester) async {
    final SyntheticImageDecoder decoder = SyntheticImageDecoder();
    final List<List<int>> windows = <List<int>>[];

    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(),
        decoder: decoder,
        onPreload: windows.add,
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -1201 * 5));
    await tester.pumpAndSettle();

    expect(indicatorLabel(tester), '6 / 10');
    expect(windows.last, <int>[3, 4, 5, 6, 7]);
    expect(decoder.requests.length, greaterThanOrEqualTo(8));
  });

  testWidgets('漫画阅读器：双击放大到 2x，再双击还原', (WidgetTester tester) async {
    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(),
        decoder: SyntheticImageDecoder(),
      ),
    );

    final Offset center = tester.getCenter(find.byType(InteractiveViewer));
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(center);
    await tester.pumpAndSettle();

    InteractiveViewer viewer =
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect(
      viewer.transformationController!.value.getMaxScaleOnAxis(),
      closeTo(2, 0.01),
    );

    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(center);
    await tester.pumpAndSettle();

    viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect(
      viewer.transformationController!.value.getMaxScaleOnAxis(),
      closeTo(1, 0.01),
    );
  });

  testWidgets('漫画阅读器：裁白边开关生效且不重新解码', (WidgetTester tester) async {
    final SyntheticImageDecoder decoder =
        SyntheticImageDecoder(whiteBorderRatio: 0.08);

    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(),
        decoder: decoder,
      ),
    );

    MediaPageTile first =
        tester.widget<MediaPageTile>(find.byType(MediaPageTile).first);
    expect(first.image, isNotNull);
    expect(first.image!.insets.isZero, isFalse);
    final int decodesWithCrop = decoder.requests.length;

    await tester.tap(find.byTooltip('关闭裁白边'));
    await tester.pumpAndSettle();

    first = tester.widget<MediaPageTile>(find.byType(MediaPageTile).first);
    expect(first.image!.insets.isZero, isTrue);
    // 只重算裁边，不重新解码。
    expect(decoder.requests.length, decodesWithCrop);
  });

  testWidgets('漫画阅读器：切章回调（上一章 / 下一章）', (WidgetTester tester) async {
    final List<ComicChapterStep> steps = <ComicChapterStep>[];

    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(),
        decoder: SyntheticImageDecoder(),
        onChapterChanged: steps.add,
      ),
    );

    await tester.tap(find.text('下一章'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('上一章'));
    await tester.pumpAndSettle();

    expect(steps, <ComicChapterStep>[
      ComicChapterStep.next,
      ComicChapterStep.previous,
    ]);
  });

  testWidgets('漫画阅读器：超长页按 4000 px 切成多片', (WidgetTester tester) async {
    final SyntheticImageDecoder decoder =
        SyntheticImageDecoder(width: 720, height: 9000);

    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(pageCount: 3),
        decoder: decoder,
      ),
    );

    final MediaPageTile tile =
        tester.widget<MediaPageTile>(find.byType(MediaPageTile).first);
    expect(tile.image!.slices.length, 3);
    for (final ImageSlice slice in tile.image!.slices) {
      expect(slice.height, lessThanOrEqualTo(4000));
    }
    expect(find.textContaining('片'), findsWidgets);
  });

  testWidgets('漫画阅读器：解码失败给人话与重试', (WidgetTester tester) async {
    await pumpMediaPage(
      tester,
      ComicReaderPage(
        sourceId: 'src',
        workId: 'work',
        chapter: buildChapter(pageCount: 2),
        decoder: SyntheticImageDecoder(failure: StateError('decode failed')),
      ),
    );

    expect(find.textContaining('稍后重试'), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);
  });
}
