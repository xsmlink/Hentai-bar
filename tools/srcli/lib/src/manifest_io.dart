/// `source.json` 的读取与校验。
///
/// 逐字段校验全部交给 `ManifestParser`（协议包是唯一事实源），这里只补两件
/// `ManifestParser` 不该管的事：
///   1. `hosts: []` 在**生成骨架阶段**是「待补全」而不是语法错误 —— 换一个占位
///      host 继续校验其它字段，并给 warning（否则 `new` 出来的东西永远 lint 不过）；
///   2. 错误定位：把 `ManifestException.field` 映射回 `source.json` 的行号。
library;

import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import 'report.dart';
import 'util.dart';

/// 空 `hosts` 时喂给解析器的占位 host（保留 `.invalid` 保留域，不指向任何真实地址）。
const String kPlaceholderHost = 'template.invalid';

/// 读取结果。
class ManifestLoad {
  const ManifestLoad({
    required this.report,
    this.manifest,
    this.raw,
    this.hostsEmpty = false,
  });

  final Report report;
  final Manifest? manifest;
  final Map<String, Object?>? raw;

  /// 原 `hosts` 是空数组（已被占位 host 替换后才解析成功）。
  final bool hostsEmpty;

  bool get ok => manifest != null;
}

String manifestPath(String pluginDir) => joinPath(pluginDir, 'source.json');

/// 读 `source.json` 并校验；问题都进 [ManifestLoad.report]。
ManifestLoad loadManifest(String pluginDir) {
  final Report report = Report.empty();
  final String display = displayPath(pluginDir, 'source.json');
  final File file = File(manifestPath(pluginDir));
  if (!file.existsSync()) {
    report.add(Issue.error(display, 1, '缺少 source.json'));
    return ManifestLoad(report: report);
  }

  final String text = file.readAsStringSync();
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    report.add(
      Issue.error(
        display,
        lineFromOffset(text, e.offset ?? 0),
        '不是合法 JSON：${e.message}',
      ),
    );
    return ManifestLoad(report: report);
  }
  if (decoded is! Map) {
    report.add(Issue.error(display, 1, 'source.json 顶层必须是对象'));
    return ManifestLoad(report: report);
  }
  final Map<String, Object?> raw = Map<String, Object?>.from(decoded);

  final Object? hostsRaw = raw['hosts'];
  final bool hostsEmpty = hostsRaw is List && hostsRaw.isEmpty;
  if (hostsEmpty) {
    report.add(
      Issue.warning(
        display,
        lineOfJsonField(text, 'hosts'),
        'hosts 为空：装包前必须补全插件真正访问的主机名'
        '（裸 host，不带 scheme / 端口 / 路径）',
      ),
    );
  }

  final Object? parseInput = hostsEmpty
      ? <String, Object?>{
          ...raw,
          'hosts': const <String>[kPlaceholderHost],
        }
      : raw;

  try {
    final Manifest manifest = ManifestParser.parse(parseInput);
    return ManifestLoad(
      report: report,
      manifest: manifest,
      raw: raw,
      hostsEmpty: hostsEmpty,
    );
  } on ManifestException catch (e) {
    report.add(
      Issue.error(
        display,
        lineOfJsonField(text, e.field),
        '${e.field}: ${e.message}',
      ),
    );
    return ManifestLoad(report: report, raw: raw, hostsEmpty: hostsEmpty);
  }
}
