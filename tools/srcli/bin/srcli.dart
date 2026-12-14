/// `srcli` 入口：薄壳，只负责把参数交给 [runCli] 并设置进程退出码。
///
/// 用法见 `dart run tools/srcli/bin/srcli.dart help`。
library;

import 'dart:io';

import 'package:srcli/srcli.dart';

Future<void> main(List<String> args) async {
  final int code = await runCli(args);
  await stdout.flush();
  await stderr.flush();
  exitCode = code;
}
