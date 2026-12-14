/// fixture 服务器入口。
///
/// 用法：
///   dart run bin/server.dart [--port 8787]
///   dart run bin/server.dart --port 0   # 随机端口，stdout 打印真实端口
///
/// 启动后会打印一行：`listening on http://127.0.0.1:<实际端口>`
library;

import 'dart:io';

import 'package:park_mock_server/router.dart';

Future<void> main(List<String> args) async {
  var port = 8787;
  for (var i = 0; i < args.length; i += 1) {
    final arg = args[i];
    if (arg == '--help' || arg == '-h') {
      stdout.writeln('usage: dart run bin/server.dart [--port <int>]  (default 8787, 0 = random)');
      return;
    }
    if (arg == '--port' && i + 1 < args.length) {
      port = int.tryParse(args[i + 1]) ?? port;
      i += 1;
      continue;
    }
    if (arg.startsWith('--port=')) {
      port = int.tryParse(arg.substring('--port='.length)) ?? port;
    }
  }

  final server = await serveMockServer(port);
  stdout.writeln('listening on http://127.0.0.1:${server.port}');
  await stdout.flush();
}
