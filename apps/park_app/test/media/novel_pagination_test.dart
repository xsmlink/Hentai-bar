import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/media/novel/novel_models.dart';
import 'package:park_media/park_media.dart' show NovelLayout, PageSlice;

String buildNovelText({int paragraphs = 100}) {
  return List<String>.generate(
    paragraphs,
    (int i) => '第 $i 段。夜色落在港口的时候，雾从水面上慢慢升起来，远处的灯一盏一盏亮起。',
  ).join('\n');
}

NovelTextFixture makeFixture({int paragraphs = 100}) {
  final String text = buildNovelText(paragraphs: paragraphs);
  return NovelTextFixture(
    chapter: NovelChapter(id: 'ch-1', title: '第 1 章 潮汐线', text: text),
    text: text,
  );
}

class NovelTextFixture {
  const NovelTextFixture({required this.chapter, required this.text});

  final NovelChapter chapter;
  final String text;
}

NovelLayout layoutFor(NovelTypography typography) => typography.toLayout(
      pageWidth: 800,
      pageHeight: 1100,
    );

void main() {
  test('分页：多页且首尾相接', () {
    final NovelTextFixture fixture = makeFixture();
    final NovelPaginator paginator = NovelPaginator();
    final List<PageSlice> pages = paginator.pagesFor(
      chapter: fixture.chapter,
      layout: layoutFor(NovelTypography.defaults),
    );

    expect(pages.length, greaterThan(1));
    expect(pages.first.startChar, 0);
    expect(pages.last.endChar, fixture.text.length);
    for (int i = 1; i < pages.length; i++) {
      expect(pages[i].startChar, pages[i - 1].endChar);
    }
  });

  test('换字号重排后，同一 charOffset 仍落在包含它的那一页', () {
    final NovelTextFixture fixture = makeFixture();
    final NovelPaginator paginator = NovelPaginator();
    const int offset = 1234;

    final List<NovelTypography> sizes = <NovelTypography>[
      const NovelTypography(fontSize: 14, lineHeight: 1.4),
      const NovelTypography(fontSize: 18, lineHeight: 1.6),
      const NovelTypography(fontSize: 26, lineHeight: 2.0),
    ];

    for (final NovelTypography typography in sizes) {
      final NovelLayout layout = layoutFor(typography);
      final List<PageSlice> pages = paginator.pagesFor(
        chapter: fixture.chapter,
        layout: layout,
      );
      final int index = paginator.pageIndexFor(
        chapter: fixture.chapter,
        layout: layout,
        charOffset: offset,
      );
      expect(pages[index].contains(offset), isTrue,
          reason: '字号 ${typography.fontSize} 时 $offset 没落在第 $index 页');
      expect(index, lessThan(pages.length));
    }
  });

  test('字号与行距夹到 14–26 / 1.4–2.0', () {
    expect(const NovelTypography(fontSize: 9).clamped().fontSize, 14);
    expect(const NovelTypography(fontSize: 40).clamped().fontSize, 26);
    expect(const NovelTypography(lineHeight: 1.0).clamped().lineHeight, 1.4);
    expect(const NovelTypography(lineHeight: 3.0).clamped().lineHeight, 2.0);
    expect(
      NovelTypography.defaults.step(1).fontSize,
      NovelTypography.defaults.fontSize + 1,
    );
    expect(
      const NovelTypography(fontSize: 26).step(1).fontSize,
      26,
      reason: '到上限后不再增长',
    );
  });

  test('分页缓存：同一排版只重排一次，改字号只新增一份', () {
    final NovelTextFixture fixture = makeFixture();
    final NovelPaginator paginator = NovelPaginator();
    final NovelLayout a = layoutFor(const NovelTypography());
    final NovelLayout b = layoutFor(const NovelTypography(fontSize: 20));

    paginator.pagesFor(chapter: fixture.chapter, layout: a);
    paginator.pagesFor(chapter: fixture.chapter, layout: a);
    expect(paginator.rebuilds, 1);

    paginator.pagesFor(chapter: fixture.chapter, layout: b);
    expect(paginator.rebuilds, 2);
    expect(paginator.cachedLayouts, 2);
  });

  test('空章节不爆：0 页、页号回落 0', () {
    final NovelPaginator paginator = NovelPaginator();
    const NovelChapter empty = NovelChapter(id: 'e', title: '空', text: '');
    final NovelLayout layout = layoutFor(const NovelTypography());
    expect(paginator.pagesFor(chapter: empty, layout: layout), isEmpty);
    expect(
      paginator.pageIndexFor(chapter: empty, layout: layout, charOffset: 99),
      0,
    );
    expect(paginator.offsetForPage(const <PageSlice>[], 0), 0);
  });
}
