import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 依赖方向与「无魔法数」的静态守门（`SPEC.md` 3.1 / 11.1 / 12.2）。
///
/// 用 grep 式的源码扫描而不是 import 图，是为了让违规信息直接指出文件与关键字。
void main() {
  List<File> dartFiles(String dir) {
    final Directory directory = Directory(dir);
    expect(directory.existsSync(), isTrue, reason: '目录不存在：$dir');
    return directory
        .listSync(recursive: true)
        .whereType<File>()
        .where((File file) => file.path.endsWith('.dart'))
        .toList();
  }

  test('UI 层不 import 数据层、http、drift', () {
    const List<String> forbidden = <String>[
      'package:park_app/data',
      'package:park_data',
      'package:http',
      'package:drift',
    ];
    for (final File file in dartFiles('lib/ui')) {
      final String source = file.readAsStringSync();
      for (final String needle in forbidden) {
        expect(
          source.contains(needle),
          isFalse,
          reason: '${file.path} 不该出现「$needle」（UI → Domain → Runtime → Storage）',
        );
      }
    }
  });

  test('UI 层不认识站点：不出现 scheme 与域名', () {
    final RegExp urlLike = RegExp(r'https?://|\.(com|net|org|io|lan)\b');
    for (final File file in dartFiles('lib/ui')) {
      final String source = file.readAsStringSync();
      expect(
        urlLike.hasMatch(source),
        isFalse,
        reason: '${file.path} 出现了 URL / 域名（SPEC 12.2 第 2 条）',
      );
    }
  });

  test('十六进制色值只允许出现在 tokens', () {
    final List<File> scanned = <File>[
      ...dartFiles('lib/ui/pages'),
      ...dartFiles('lib/ui/widgets'),
      ...dartFiles('lib/app'),
    ];
    for (final File file in scanned) {
      expect(
        file.readAsStringSync().contains('Color(0x'),
        isFalse,
        reason: '${file.path} 里出现了硬编码色值，应改为 Token / colorScheme',
      );
    }

    // tokens 里必须真的有色值（否则上面那条断言毫无意义）。
    final String tokens =
        File('lib/ui/tokens/color_tokens.dart').readAsStringSync();
    expect(tokens.contains('Color(0x'), isTrue);
  });

  test('Domain 层不依赖 Flutter（可搬去纯 Dart 测试）', () {
    for (final File file in dartFiles('lib/domain')) {
      final String source = file.readAsStringSync();
      for (final String needle in <String>[
        'package:flutter',
        'package:material_ui',
        'package:drift',
        'package:http',
      ]) {
        expect(
          source.contains(needle),
          isFalse,
          reason: '${file.path} 不该依赖「$needle」',
        );
      }
    }
  });

  test('页面与组件都从 tokens 取样式（无脏 import 绕过）', () {
    final RegExp tokenUse = RegExp(r'\bPark[A-Z]');
    for (final File file in <File>[
      ...dartFiles('lib/ui/pages'),
      ...dartFiles('lib/ui/widgets'),
    ]) {
      final String source = file.readAsStringSync();
      if (!tokenUse.hasMatch(source)) continue;
      expect(
        source.contains("import '../tokens/"),
        isTrue,
        reason: '${file.path} 用了 Park* Token 却没 import tokens',
      );
    }
  });
}
