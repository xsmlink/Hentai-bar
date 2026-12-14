import 'package:park_media/park_media.dart';
import 'package:test/test.dart';

const NovelLayout _small = NovelLayout(
  fontSize: 14,
  pageWidth: 360,
  pageHeight: 640,
  marginH: 16,
  marginV: 16,
);

const NovelLayout _large = NovelLayout(
  fontSize: 26,
  pageWidth: 360,
  pageHeight: 640,
  marginH: 16,
  marginV: 16,
);

String _paragraph(int chars) => '深空拾荒者' * (chars ~/ 5) + '字' * (chars % 5);

void main() {
  group('NovelLayout', () {
    test('字号与行距越界时夹到边界', () {
      final layout = NovelLayout.clamped(
        fontSize: 99,
        lineHeight: 0.1,
        paragraphSpacingEm: 9,
        pageWidth: 360,
        pageHeight: 640,
      );
      expect(layout.fontSize, kMaxFontSize);
      expect(layout.lineHeight, kMinLineHeight);
      expect(layout.paragraphSpacingEm, kMaxParagraphSpacingEm);
    });

    test('过小的字号夹到 14，NaN 也不炸', () {
      final layout = NovelLayout.clamped(
        fontSize: double.nan,
        lineHeight: double.nan,
        pageWidth: 0,
        pageHeight: 0,
        marginH: double.infinity,
        marginV: 9999,
      );
      expect(layout.fontSize, kMinFontSize);
      expect(layout.lineHeight, 1.6);
      expect(layout.contentWidth, greaterThan(0));
      expect(layout.contentHeight, greaterThan(0));
    });

    test('缓存 key 随排版参数变化', () {
      expect(_small.paginationCacheKey('c1'), isNot(_large.paginationCacheKey('c1')));
      expect(
        _small.paginationCacheKey('c1'),
        _small.copyWith().paginationCacheKey('c1'),
      );
    });
  });

  group('paginate', () {
    final text = List<String>.generate(12, (int i) => _paragraph(200)).join('\n');

    test('字号越大页数越多', () {
      final small = paginate(text, _small);
      final large = paginate(text, _large);
      expect(small.length, greaterThan(1));
      expect(large.length, greaterThan(small.length));
    });

    test('页区间首尾相接且覆盖全文', () {
      for (final layout in <NovelLayout>[_small, _large]) {
        final pages = paginate(text, layout);
        expect(pages.first.startChar, 0);
        expect(pages.last.endChar, text.length);
        for (var i = 0; i + 1 < pages.length; i++) {
          expect(pages[i].endChar, pages[i + 1].startChar);
          expect(pages[i].startChar, lessThan(pages[i].endChar));
        }
      }
    });

    test('charOffset 在任意字号下都落回同一页序区间', () {
      final small = paginate(text, _small);
      final large = paginate(text, _large);
      for (var i = 0; i < small.length; i++) {
        final offset = small[i].startChar;
        expect(pageOfOffset(small, offset), i);
        // 换字号后同一个偏移仍能被某一页包含（进度不丢）。
        final j = pageOfOffset(large, offset);
        expect(large[j].contains(offset), isTrue);
      }
      for (var i = 0; i < large.length; i++) {
        expect(pageOfOffset(large, large[i].startChar), i);
      }
    });

    test('页尾优先落在段落边界', () {
      final firstPara = _paragraph(23); // 字号 14 下正好一行
      final secondPara = _paragraph(600);
      final two = '$firstPara\n$secondPara';
      final pages = paginate(two, _small);
      expect(pages.length, greaterThan(1));
      expect(pages.first.endChar, firstPara.length + 1); // 含换行，切在段落之间
    });

    test('超长单段自动分页', () {
      final pages = paginate(_paragraph(3000), _small);
      expect(pages.length, greaterThan(1));
      expect(pages.first.endChar, lessThan(3000));
      expect(pages.last.endChar, 3000);
    });

    test('emoji 与代理对不被拆开', () {
      final emojiText = '深😀空🚀拾荒者🧪' * 200;
      final pages = paginate(emojiText, _small);
      expect(pages.length, greaterThan(1));
      for (final page in pages) {
        for (final boundary in <int>[page.startChar, page.endChar]) {
          if (boundary <= 0 || boundary >= emojiText.length) continue;
          final prev = emojiText.codeUnitAt(boundary - 1);
          final at = emojiText.codeUnitAt(boundary);
          expect(prev >= 0xD800 && prev <= 0xDBFF, isFalse,
              reason: '边界 $boundary 落在代理对中间');
          expect(at >= 0xDC00 && at <= 0xDFFF, isFalse,
              reason: '边界 $boundary 从半个代理对开始');
        }
      }
    });

    test('空文本与纯空白返回 0 页', () {
      expect(paginate('', _small), isEmpty);
      expect(paginate('\n\n\n', _small), isEmpty);
      expect(paginate('   \n  ', _small), isEmpty);
    });

    test('越界排版参数不抛异常', () {
      final pages = paginate(
        text,
        const NovelLayout(fontSize: 999, pageWidth: 10, pageHeight: 10),
      );
      expect(pages, isNotEmpty);
      expect(pages.last.endChar, text.length);
    });
  });

  group('pageOfOffset / clampOffset', () {
    final pages = paginate(List<String>.generate(6, (int i) => _paragraph(300)).join('\n'), _small);

    test('偏移夹取', () {
      const text = '深空拾荒者';
      expect(clampOffset(text, -5), 0);
      expect(clampOffset(text, 3), 3);
      expect(clampOffset(text, 999), text.length);
      expect(clampOffset('', 42), 0);
    });

    test('不落在代理对中间', () {
      const text = '😀ab';
      expect(clampOffset(text, 1), 0); // 低代理位往下退一格
      expect(clampOffset(text, 2), 2);
    });

    test('偏移极值都映射到合法页序', () {
      expect(pageOfOffset(pages, -1), 0);
      expect(pageOfOffset(pages, 0), 0);
      expect(pageOfOffset(pages, 1 << 30), pages.length - 1);
      expect(pageOfOffset(const <PageSlice>[], 0), 0);
    });
  });
}
