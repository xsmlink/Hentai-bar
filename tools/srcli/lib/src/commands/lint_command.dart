/// `srcli lint`：插件静态检查（`SPEC.md` 14 + `docs/contracts/p1-api.md` 2）。
///
/// 只做静态检查，不执行插件代码、不联网。输出格式固定 `level file:line message`，
/// 有 error 时退出码 1（见 [SrExitCode]）。
library;

import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import '../manifest_io.dart';
import '../report.dart';
import '../util.dart';

/// 插件侧禁止使用的宿主/浏览器 API。
///
/// `fetch(` 单独处理：`bridge.fetch(` 是唯一合法取数入口，不能误杀。
const List<String> kForbiddenApis = <String>[
  'eval(',
  'new Function',
  'XMLHttpRequest',
  'require(',
  'process.',
  'fetch(',
  'WebSocket',
  'importScripts',
];

/// 四个方法名（顺序即报告顺序）。
const List<String> kRequiredMethods = <String>[
  'feed',
  'search',
  'detail',
  'chapter',
];

/// 检查一个插件目录，返回汇总报告。
Report lintPlugin(String pluginDir) {
  final Report report = Report.empty();
  final Directory dir = Directory(pluginDir);
  if (!dir.existsSync()) {
    report.add(Issue.error(pluginDir, 1, '目录不存在'));
    return report;
  }

  final ManifestLoad load = loadManifest(pluginDir);
  report.addAll(load.report.issues);
  final Manifest? manifest = load.manifest;

  if (manifest != null) {
    final String dirName = basename(trimTrailingSlash(dir.path));
    if (dirName != manifest.id) {
      report.add(
        Issue.warning(
          displayPath(pluginDir, 'source.json'),
          1,
          'id「${manifest.id}」与目录名「$dirName」不一致（不影响安装，'
          '但四个源放在一起时容易指错）',
        ),
      );
    }
    final File entry = File(joinPath(pluginDir, manifest.entry));
    if (!entry.existsSync()) {
      report.add(
        Issue.error(
          displayPath(pluginDir, manifest.entry),
          1,
          'entry 指向的入口文件不存在',
        ),
      );
    }
  }

  report.addAll(lintMainJs(pluginDir));
  return report;
}

/// 检查 `main.js`：注册调用、四个方法、禁用 API、错误码。
List<Issue> lintMainJs(String pluginDir) {
  final List<Issue> issues = <Issue>[];
  final String display = displayPath(pluginDir, 'main.js');
  final File file = File(joinPath(pluginDir, 'main.js'));
  if (!file.existsSync()) {
    issues.add(Issue.error(display, 1, '缺少 main.js（协议 v1 只支持单入口 main.js）'));
    return issues;
  }
  final String js = file.readAsStringSync();
  if (js.trim().isEmpty) {
    issues.add(Issue.error(display, 1, 'main.js 为空'));
    return issues;
  }

  final int registerAt = js.indexOf('Source.register');
  final int registerLine = registerAt < 0 ? 1 : lineFromOffset(js, registerAt);
  if (!RegExp(r'Source\.register\s*\(').hasMatch(js)) {
    issues.add(
      Issue.error(
        display,
        registerLine,
        'main.js 未调用 Source.register(…)（协议入口）',
      ),
    );
  }

  for (final String method in kRequiredMethods) {
    final RegExp keyPattern = RegExp(
      '(?:\\b$method\\s*[:(]|[\'"]$method[\'"]\\s*:)',
    );
    if (!keyPattern.hasMatch(js)) {
      issues.add(
        Issue.error(
          display,
          registerLine,
          'Source.register 对象缺少「$method」'
          '（四个方法 feed/search/detail/chapter 必须都注册）',
        ),
      );
    }
  }

  issues.addAll(_forbiddenApis(js, display));
  issues.addAll(_errorCodes(js, display));
  return issues;
}

List<Issue> _forbiddenApis(String js, String display) {
  final List<Issue> issues = <Issue>[];
  final List<String> lines = js.split('\n');
  final Set<String> seen = <String>{};

  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    for (final String api in kForbiddenApis) {
      int from = 0;
      while (true) {
        final int at = line.indexOf(api, from);
        if (at < 0) break;
        from = at + api.length;
        if (!_isBoundary(line, at)) continue;
        if (api == 'fetch(' && _isBridgeFetch(line, at)) continue;
        final String key = '$i:$api';
        if (!seen.add(key)) continue;
        final String hint = api == 'fetch('
            ? '取数据只能用 bridge.fetch'
            : '插件侧只有 Source / bridge / console / JSON 四个全局';
        issues.add(
          Issue.error(display, i + 1, '禁止使用 $api —— $hint'),
        );
      }
    }
  }
  return issues;
}

/// 前一个字符是否为标识符字符（避免把 `retrieval(` 当成 `eval(`）。
bool _isBoundary(String line, int at) {
  if (at == 0) return true;
  final int code = line.codeUnitAt(at - 1);
  final bool identifier = (code >= 0x30 && code <= 0x39) || // 0-9
      (code >= 0x41 && code <= 0x5A) || // A-Z
      (code >= 0x61 && code <= 0x7A) || // a-z
      code == 0x5F || // _
      code == 0x24; // \$
  return !identifier;
}

/// `bridge.fetch(` / `bridge?.fetch(` 是白名单调用，放行。
bool _isBridgeFetch(String line, int at) {
  final String prefix = line.substring(0, at).trimRight();
  return prefix.endsWith('bridge.') || prefix.endsWith('bridge?.');
}

final RegExp _codePattern = RegExp(r'\bE_[A-Z][A-Z0-9_]*\b');

List<Issue> _errorCodes(String js, String display) {
  final List<Issue> issues = <Issue>[];
  final List<String> lines = js.split('\n');
  final Set<String> seen = <String>{};
  for (int i = 0; i < lines.length; i++) {
    for (final RegExpMatch m in _codePattern.allMatches(lines[i])) {
      final String code = m.group(0)!;
      if (kFrozenErrorCodes.contains(code)) continue;
      if (!seen.add(code)) continue;
      issues.add(
        Issue.error(
          display,
          i + 1,
          '错误码「$code」不在冻结表内（可用：${_frozenPreview()}）',
        ),
      );
    }
  }
  return issues;
}

String _frozenPreview() {
  final List<String> codes = kFrozenErrorCodes.toList()..sort();
  return codes.join(' ');
}
