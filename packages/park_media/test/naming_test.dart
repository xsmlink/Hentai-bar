import 'package:park_media/park_media.dart';
import 'package:test/test.dart';

void main() {
  group('cbzFileName', () {
    test('基本形状：作品名 - 章节名.cbz', () {
      expect(cbzFileName('深空拾荒者', '第1章 启程'), '深空拾荒者 - 第1章 启程.cbz');
    });

    test('去掉 /\\:*?"<>| 与控制字符，折叠空白', () {
      expect(
        cbzFileName('深空 / 拾荒者', '第1章: 序'),
        '深空 拾荒者 - 第1章 序.cbz',
      );
      expect(
        cbzFileName('a\\b:c*d?e"f<g>h|i', 'j\u0000k\u001Fl'),
        'abcdefghi - jkl.cbz',
      );
    });

    test('去首尾的点与空格', () {
      expect(cbzFileName('  .. 深空 ..  ', '..章节..'), '深空 - 章节.cbz');
    });

    test('超长标题按段截断到 80 码位，扩展名保留', () {
      final longWork = '作' * 300;
      final longChapter = '章' * 300;
      final name = cbzFileName(longWork, longChapter);
      expect(name.endsWith('.cbz'), isTrue);
      final body = name.substring(0, name.length - 4);
      final parts = body.split(' - ');
      expect(parts.length, 2);
      expect(parts[0].runes.length, 80);
      expect(parts[1].runes.length, 80);
    });

    test('截断不拆代理对', () {
      final emojiTitle = '😀' * 200;
      final name = cbzFileName(emojiTitle, '章节');
      final work = name.substring(0, name.length - 4).split(' - ').first;
      expect(work.runes.length, 80);
      expect(work.runes.every((int r) => r == 0x1F600), isTrue);
    });

    test('空标题回退未命名', () {
      expect(cbzFileName('', ''), '未命名 - 未命名.cbz');
      expect(cbzFileName('///', '  '), '未命名 - 未命名.cbz');
    });
  });

  group('cachePath', () {
    test('与 8.1 的 sourceId/workId/chapterId/page 一致', () {
      expect(
        cachePath(
          sourceId: 'com.demo.comic',
          workId: 'comic-1',
          chapterId: 'comic-1-c1',
          page: 3,
        ),
        'com.demo.comic/comic-1/comic-1-c1/3',
      );
    });

    test('段内同样清洗，不会穿越目录', () {
      final path = cachePath(
        sourceId: '../a',
        workId: 'b/c',
        chapterId: 'c:1',
        page: 0,
      );
      // 开头的点也被去掉，`../a` 变成 `a`：不会生成隐藏目录，也不会跳出缓存根。
      expect(path, 'a/bc/c1/0');
      expect(path.split('/').length, 4);
      expect(path.startsWith('/'), isFalse);
    });

    test('空段回退未命名，负页号夹到 0', () {
      expect(
        cachePath(sourceId: '', workId: '   ', chapterId: '///', page: -2),
        '未命名/未命名/未命名/0',
      );
    });

    test('首页是 0 而不是 1', () {
      final path = cachePath(
        sourceId: 's',
        workId: 'w',
        chapterId: 'c',
        page: 0,
      );
      expect(path, 's/w/c/0');
      expect(path.endsWith('/0'), isTrue);
    });
  });
}
