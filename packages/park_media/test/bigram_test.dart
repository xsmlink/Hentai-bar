import 'package:park_media/park_media.dart';
import 'package:test/test.dart';

void main() {
  group('bigrams', () {
    test('连续汉字按相邻两字切', () {
      expect(bigrams('深空拾荒者'), <String>['深空', '空拾', '拾荒', '荒者']);
    });

    test('ASCII 连续字母数字整体保留并小写', () {
      expect(bigrams('Hello World 123'), <String>['hello', 'world', '123']);
      expect(bigrams('A1b2'), <String>['a1b2']);
    });

    test('孤立单字整体输出', () {
      expect(bigrams('深'), <String>['深']);
      expect(bigrams('深 空'), <String>['深', '空']);
    });

    test('空串与全标点没有任何词', () {
      expect(bigrams(''), isEmpty);
      expect(bigrams('   '), isEmpty);
      expect(bigrams('，。！？：；「」（）—…'), isEmpty);
      expect(bigrams('１２３，'), isEmpty); // 全角数字不是 ASCII 字母数字
    });

    test('数字与汉字混排只在字串内切', () {
      expect(bigrams('第12章 深空拾荒'), <String>['第', '12', '章', '深空', '空拾', '拾荒']);
    });

    test('emoji 与全角标点作分隔符，不跨它们造词', () {
      expect(bigrams('深😀空'), <String>['深', '空']);
      expect(bigrams('深空😀拾荒'), <String>['深空', '拾荒']);
      expect(bigrams('深空。拾荒'), <String>['深空', '拾荒']);
    });

    test('超长串不抛异常', () {
      final long = '深空拾荒者' * 1000; // 5000 字，一个连续汉字游程
      final tokens = bigrams(long);
      expect(tokens.length, 5000 - 1);
      expect(tokens.first, '深空');
      expect(tokens.last, '荒者');
    });
  });

  group('ftsQuery', () {
    test('bigram 短语 + AND', () {
      expect(ftsQuery('深空拾荒'), '"深空" AND "空拾" AND "拾荒"');
    });

    test('单字走前缀，才能命中以它开头的 bigram', () {
      expect(ftsQuery('深'), '"深"*');
    });

    test('去重但保持顺序', () {
      expect(ftsQuery('深深深'), '"深深"');
      expect(ftsQuery('深空 深空'), '"深空"');
    });

    test('空输入返回空串', () {
      expect(ftsQuery(''), '');
      expect(ftsQuery('   '), '');
      expect(ftsQuery('，。！？'), '');
    });

    test('数字混排与长串都不抛异常，且词数有上限', () {
      expect(ftsQuery('hello 深空 123'), '"hello" AND "深空" AND "123"');
      // 200 个互不相同的汉字 → 199 个互不相同的 bigram，被 kMaxFtsTerms 截断。
      final wide = String.fromCharCodes(List<int>.generate(200, (int i) => 0x4E00 + i));
      final query = ftsQuery(wide);
      expect(query.split(' AND ').length, kMaxFtsTerms);
      expect(query.startsWith('"'), isTrue);
      expect(query.endsWith('"'), isTrue);
    });
  });
}
