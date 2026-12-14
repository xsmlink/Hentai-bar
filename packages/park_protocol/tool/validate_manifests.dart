// 用协议包校验任意目录下的 source.json（开发期快速自检；srcli lint 是正式入口）。
//
//   dart run tool/validate_manifests.dart ../../fixtures/plugins
import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

void main(List<String> args) {
  final Directory root = Directory(args.isEmpty ? '../../fixtures/plugins' : args.first);
  final List<File> files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((File f) => f.path.endsWith('source.json'))
      .toList()
    ..sort((File a, File b) => a.path.compareTo(b.path));
  int failed = 0;
  for (final File f in files) {
    try {
      final Manifest m = ManifestParser.parse(jsonDecode(f.readAsStringSync()));
      stdout.writeln('OK   ${f.path}  ${m.id} ${m.version} '
          '[${m.mediaKinds.map((MediaKind k) => k.wire).join(',')}] hosts=${m.hosts}');
    } on ManifestException catch (e) {
      failed++;
      stdout.writeln('FAIL ${f.path}  $e');
    } on FormatException catch (e) {
      failed++;
      stdout.writeln('FAIL ${f.path}  invalid JSON: ${e.message}');
    }
  }
  stdout.writeln('${files.length - failed}/${files.length} manifest 通过');
  exitCode = failed == 0 ? 0 : 1;
}
