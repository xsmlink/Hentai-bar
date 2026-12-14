/// `srcli new <id> --dir <path>`：生成插件骨架（`SPEC.md` 14）。
///
/// 目录约定：`--dir` 给的是**父目录**时，插件建在 `<path>/<id>`（与 `cargo new`
/// 的手感一致）；若 `<path>` 的最后一段已经等于 `id`，就直接用它。
/// 好处是 `lint` 不会因为「目录名 ≠ id」多报一条 warning。
library;

import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import '../manifest_io.dart';
import '../plugin_template.dart';
import '../report.dart';
import '../util.dart';

/// `new` 的参数。
class NewOptions {
  const NewOptions({
    required this.id,
    required this.dir,
    this.flat = false,
    this.force = false,
  });

  final String id;
  final String dir;

  /// 直接写进 `--dir`，不再套一层 `<id>`。
  final bool flat;

  /// 目标目录非空时覆盖。
  final bool force;
}

/// 生成骨架，返回退出码。
int runNew(NewOptions options, {StringSink? out, StringSink? err}) {
  final StringSink o = out ?? stdout;
  final StringSink e = err ?? stderr;

  final String? idError = _validateId(options.id);
  if (idError != null) {
    e.writeln('error <${options.id}>: $idError');
    return SrExitCode.failed;
  }

  final String parent = trimTrailingSlash(options.dir);
  final bool child = !options.flat && basename(parent) != options.id;
  final String target = child ? joinPath(parent, options.id) : parent;

  final Directory targetDir = Directory(target);
  if (targetDir.existsSync()) {
    final List<FileSystemEntity> children = targetDir.listSync();
    if (children.isNotEmpty && !options.force) {
      e.writeln('目标目录非空：$target（加 --force 覆盖）');
      return SrExitCode.failed;
    }
  }
  targetDir.createSync(recursive: true);

  final List<String> created = <String>[];
  for (final MapEntry<String, String> file in <String, String>{
    'source.json': buildSourceJson(options.id),
    'main.js': buildMainJs(),
    'README.md': buildReadme(options.id),
    'assets/.gitkeep': '',
  }.entries) {
    final String path = joinPath(target, file.key);
    final Directory parentDir =
        Directory(path.substring(0, path.lastIndexOf('/')));
    parentDir.createSync(recursive: true);
    File(path).writeAsStringSync(file.value);
    created.add(displayPath(target, file.key));
  }

  o.writeln('已生成插件骨架：$target');
  if (child) {
    o.writeln('（--dir 当作父目录，插件建在 <path>/<id>；想直接写进 <path> 用 --flat）');
  }
  for (final String path in created) {
    o.writeln('  + $path');
  }
  o.writeln('');
  o.writeln('下一步：');
  o.writeln('  1. 补全 source.json 的 hosts（现在是空数组，lint 会报 warning）');
  o.writeln('  2. 在 main.js 里实现 feed / search / detail / chapter');
  o.writeln('  3. dart run tools/srcli/bin/srcli.dart lint $target');
  return SrExitCode.ok;
}

/// 用协议包校验 id 合法性（不自己另写一份正则）。
String? _validateId(String id) {
  final String json = jsonEncode(<String, Object?>{
    'id': id,
    'name': id,
    'version': kTemplateVersion,
    'apiVersion': 1,
    'mediaKind': kTemplateMediaKinds,
    'entry': 'main.js',
    'hosts': <String>[kPlaceholderHost],
    'capabilities': <String, Object?>{
      'feed': true,
      'search': true,
      'detail': true,
      'chapter': true,
    },
  });
  try {
    ManifestParser.parse(jsonDecode(json));
    return null;
  } on ManifestException catch (e) {
    return '${e.field}: ${e.message}';
  }
}
