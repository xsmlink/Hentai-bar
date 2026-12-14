/// 路径与文件系统小工具。
///
/// 这里不引 `package:path`（本工具链只允许 `park_protocol` 一个依赖）；
/// 目标是 Android/Ubuntu 的 POSIX 路径，用 `/` 拼接足够。
library;

import 'dart:io';

/// 拼接路径；`b` 为绝对路径时直接返回 `b`。
String joinPath(String a, String b) {
  if (b.isEmpty) return a;
  if (b.startsWith('/')) return b;
  if (a.isEmpty || a == '.') return b;
  return a.endsWith('/') ? '$a$b' : '$a/$b';
}

/// 去掉末尾 `/`（根目录除外）。
String trimTrailingSlash(String path) {
  String out = path;
  while (out.length > 1 && out.endsWith('/')) {
    out = out.substring(0, out.length - 1);
  }
  return out;
}

/// 路径最后一段。
String basename(String path) {
  final String p = trimTrailingSlash(path);
  final int i = p.lastIndexOf('/');
  return i < 0 ? p : p.substring(i + 1);
}

/// 目录列表（按名字排序，只含文件）。
List<File> listFiles(Directory dir) {
  if (!dir.existsSync()) return const <File>[];
  final List<File> files = dir
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .toList();
  files.sort((File a, File b) => a.path.compareTo(b.path));
  return files;
}

/// 递归列出目录下的空目录（相对路径，末尾带 `/`）。
List<String> listEmptyDirs(Directory dir, {String prefix = ''}) {
  if (!dir.existsSync()) return const <String>[];
  final List<String> out = <String>[];
  final List<FileSystemEntity> children = dir.listSync(followLinks: false);
  if (children.isEmpty && prefix.isNotEmpty) {
    out.add(prefix.endsWith('/') ? prefix : '$prefix/');
    return out;
  }
  for (final FileSystemEntity child in children) {
    if (child is Directory) {
      final String name = basename(child.path);
      out.addAll(listEmptyDirs(child, prefix: joinPath(prefix, name)));
    }
  }
  return out;
}

/// 从 `start` 向上找仓库根（以 `packages/park_protocol/pubspec.yaml` 为标记）。
///
/// 找不到时返回 `start` 本身。
String findRepoRoot(String start) {
  String current = trimTrailingSlash(Directory(start).absolute.path);
  while (true) {
    final String marker =
        joinPath(current, 'packages/park_protocol/pubspec.yaml');
    if (File(marker).existsSync()) return current;
    final int i = current.lastIndexOf('/');
    if (i <= 0) return trimTrailingSlash(Directory(start).absolute.path);
    current = current.substring(0, i);
  }
}

/// 报告里显示的文件名：`pluginDir` 是 `.` 时只显示文件名。
String displayPath(String pluginDir, String name) {
  final String dir = trimTrailingSlash(pluginDir);
  return dir == '.' || dir.isEmpty ? name : '$dir/$name';
}

/// 字符偏移 → 1 起的行号。
int lineFromOffset(String text, int offset) {
  final int limit =
      offset < 0 ? 0 : (offset > text.length ? text.length : offset);
  int line = 1;
  for (int i = 0; i < limit; i++) {
    if (text.codeUnitAt(i) == 0x0A) line++;
  }
  return line;
}

/// JSON 字段 → 所在行号（尽力而为：字段不存在返回 1）。
///
/// `field` 允许是 `capabilities.feed` / `hosts[0]` 这类路径，取最后一段查 `"名字":`。
int lineOfJsonField(String text, String field) {
  String segment = field;
  final int dot = segment.lastIndexOf('.');
  if (dot >= 0) segment = segment.substring(dot + 1);
  final int bracket = segment.indexOf('[');
  if (bracket >= 0) segment = segment.substring(0, bracket);
  if (segment.isEmpty) return 1;
  final RegExp pattern = RegExp('"${RegExp.escape(segment)}"\\s*:');
  final int index = text.indexOf(pattern);
  return index < 0 ? 1 : lineFromOffset(text, index);
}
