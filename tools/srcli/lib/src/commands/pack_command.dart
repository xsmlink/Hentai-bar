/// `srcli pack <pluginDir> [--out <dir>]`：按 `SPEC.md` 13.1 打 zip，
/// 算 sha256 与字节数，stdout 打印可直接粘进 `index.json` 的那一条（13.2）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import '../manifest_io.dart';
import '../report.dart';
import '../sha256.dart';
import '../util.dart';
import '../zip_writer.dart';
import 'lint_command.dart';

/// 索引里的下载地址占位（`.invalid` 是保留域，永远不会被误解析成真实站点）。
const String kIndexUrlPrefix = 'https://example.invalid/plugins/';

const JsonEncoder _pretty = JsonEncoder.withIndent('  ');

/// `pack` 的参数。
class PackOptions {
  const PackOptions(
      {required this.pluginDir, this.outDir, this.skipLint = false});

  final String pluginDir;

  /// 输出目录，默认当前目录。
  final String? outDir;

  /// 跳过 lint 门禁（只建议在排查工具链自身时用）。
  final bool skipLint;
}

/// `pack` 的结果。
class PackOutcome {
  const PackOutcome({
    required this.exitCode,
    required this.report,
    this.zipPath,
    this.indexEntry,
    this.sha256,
    this.size,
  });

  final int exitCode;
  final Report report;
  final String? zipPath;
  final Map<String, Object?>? indexEntry;
  final String? sha256;
  final int? size;

  /// stdout 上那段可直接粘进 `index.json` 的 JSON。
  String? get indexJson =>
      indexEntry == null ? null : '${_pretty.convert(indexEntry!)}';
}

/// 打包并输出索引条目。
PackOutcome runPack(
  PackOptions options, {
  StringSink? out,
  StringSink? err,
  DateTime? modified,
}) {
  final StringSink o = out ?? stdout;
  final StringSink e = err ?? stderr;
  final Report report = Report.empty();

  // 门禁：manifest 必须能过解析；lint 有 error 时拒绝打包。
  if (!options.skipLint) {
    final Report lint = lintPlugin(options.pluginDir);
    report.addAll(lint.issues);
    for (final Issue issue in lint.sorted()) {
      e.writeln(issue.format());
    }
    if (lint.hasError) {
      e.writeln('打包中止：lint 有 ${lint.errorCount} 条 error（先修再 pack）');
      return PackOutcome(exitCode: SrExitCode.failed, report: report);
    }
  } else {
    final ManifestLoad load = loadManifest(options.pluginDir);
    report.addAll(load.report.issues);
    if (!load.ok) {
      for (final Issue issue in report.sorted()) {
        e.writeln(issue.format());
      }
      e.writeln('打包中止：manifest 不合法');
      return PackOutcome(exitCode: SrExitCode.failed, report: report);
    }
  }

  final ManifestLoad load = loadManifest(options.pluginDir);
  final Manifest? manifest = load.manifest;
  if (manifest == null) {
    for (final Issue issue in load.report.sorted()) {
      e.writeln(issue.format());
    }
    e.writeln('打包中止：manifest 不合法');
    return PackOutcome(exitCode: SrExitCode.failed, report: report);
  }
  if (load.hostsEmpty && options.skipLint) {
    e.writeln('warning ${displayPath(options.pluginDir, 'source.json')}:1 '
        'hosts 为空，装包后宿主会拒绝一切 bridge.fetch');
  }

  final List<ZipEntry> entries = _collectEntries(options.pluginDir, manifest);
  if (entries.isEmpty) {
    e.writeln('打包中止：没有可打包的文件');
    return PackOutcome(exitCode: SrExitCode.failed, report: report);
  }

  final List<int> bytes = buildZip(entries, modified: modified);
  final String baseName = _packageBaseName(manifest);
  final String fileName = '$baseName-${manifest.version}.zip';
  final String outDir = trimTrailingSlash(options.outDir ?? '.');
  final File zipFile = File(joinPath(outDir, fileName));
  zipFile.parent.createSync(recursive: true);
  zipFile.writeAsBytesSync(bytes);

  final String digest = Sha256.hexDigest(bytes);
  final Map<String, Object?> indexEntry = <String, Object?>{
    'id': manifest.id,
    'name': manifest.name,
    'version': manifest.version.toString(),
    'apiVersion': manifest.apiVersion,
    'mediaKind': <String>[
      for (final MediaKind kind in manifest.mediaKinds) kind.wire,
    ],
    'url': '$kIndexUrlPrefix$fileName',
    'sha256': digest,
    'size': bytes.length,
  };

  e.writeln('# 已写出 ${zipFile.path}（${bytes.length} 字节，${entries.length} 个条目）');
  e.writeln('# url 是占位，发布前把 $kIndexUrlPrefix 换成真实静态地址');
  if (manifest.minHostVersion != null) {
    e.writeln('# manifest 里写了 minHostVersion=${manifest.minHostVersion}，'
        '需要的话自己加进索引条目');
  }
  o.writeln('${_pretty.convert(indexEntry)}');

  return PackOutcome(
    exitCode: SrExitCode.ok,
    report: report,
    zipPath: zipFile.path,
    indexEntry: indexEntry,
    sha256: digest,
    size: bytes.length,
  );
}

List<ZipEntry> _collectEntries(String pluginDir, Manifest manifest) {
  final List<ZipEntry> entries = <ZipEntry>[];
  final List<String> names = <String>['source.json', manifest.entry];
  if (File(joinPath(pluginDir, 'README.md')).existsSync()) {
    names.add('README.md');
  }
  for (final String name in names) {
    final File file = File(joinPath(pluginDir, name));
    if (!file.existsSync()) continue;
    entries.add(ZipEntry(name, file.readAsBytesSync()));
  }

  final Directory assets = Directory(joinPath(pluginDir, 'assets'));
  for (final File file in listFiles(assets)) {
    final String relative =
        file.path.substring(trimTrailingSlash(pluginDir).length + 1);
    entries.add(ZipEntry(relative, file.readAsBytesSync()));
  }
  for (final String dir in listEmptyDirs(assets, prefix: 'assets')) {
    entries.add(ZipEntry(dir, const <int>[], isDirectory: true));
  }
  return entries;
}

/// 包名：优先用 manifest `name`（去掉文件系统不友好字符），退化到 `id`。
String _packageBaseName(Manifest manifest) {
  String base = manifest.name
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-')
      .replaceAll(RegExp(r'-{2,}'), '-')
      .replaceAll(RegExp(r'^[-.]+|[-.]+$'), '');
  if (base.isEmpty || base == '.' || base == '..') base = manifest.id;
  return base;
}
