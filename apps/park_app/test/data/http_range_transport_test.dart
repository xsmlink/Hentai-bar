import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:park_app/data/download/download_transport.dart';
import 'package:park_app/data/download/http_range_transport.dart';

/// 本地 HTTP 服务：支持 Range，用来验证真实下载传输（不连外网）。
Future<HttpServer> startServer(Uint8List payload, {int status = 200}) async {
  final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((HttpRequest req) async {
    if (status != 200) {
      req.response.statusCode = status;
      await req.response.close();
      return;
    }
    final String? range = req.headers.value(HttpHeaders.rangeHeader);
    if (range != null) {
      final int from = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
      final List<int> slice = payload.sublist(from);
      req.response.statusCode = 206;
      req.response.headers.set(HttpHeaders.contentLengthHeader, slice.length);
      req.response.add(slice);
    } else {
      req.response.add(payload);
    }
    await req.response.close();
  });
  return server;
}

void main() {

  test('整单元下载：字节一致，标记完成', () async {
    final Uint8List payload = Uint8List.fromList(List<int>.generate(100, (int i) => i));
    final HttpServer server = await startServer(payload);
    addTearDown(() => server.close(force: true));
    final HttpRangeTransport t = HttpRangeTransport(
      resolver: (String key) async => <String>['http://127.0.0.1:${server.port}/p1.jpg'],
    );
    addTearDown(t.close);

    final TransportChunk chunk = await t.fetchUnit('c', 0);
    expect(chunk.bytes, payload);
    expect(chunk.complete, isTrue);
  });

  test('断点续传：带 fromByte 只拿剩余字节', () async {
    final Uint8List payload = Uint8List.fromList(List<int>.generate(100, (int i) => i));
    final HttpServer server = await startServer(payload);
    addTearDown(() => server.close(force: true));
    final HttpRangeTransport t = HttpRangeTransport(
      resolver: (String key) async => <String>['http://127.0.0.1:${server.port}/p1.jpg'],
    );
    addTearDown(t.close);

    final TransportChunk chunk = await t.fetchUnit('c', 0, fromByte: 40);
    expect(chunk.bytes.length, 60);
    expect(chunk.bytes.first, 40);
  });

  test('单元越界 → E_NOTFOUND；服务端错误 → E_NETWORK', () async {
    final Uint8List payload = Uint8List.fromList(<int>[1, 2, 3]);
    final HttpServer ok = await startServer(payload);
    addTearDown(() => ok.close(force: true));
    final HttpRangeTransport t = HttpRangeTransport(
      resolver: (String key) async => <String>['http://127.0.0.1:${ok.port}/p1.jpg'],
    );
    addTearDown(t.close);
    await expectLater(
      t.fetchUnit('c', 9),
      throwsA(isA<DownloadTransportFailure>()
          .having((DownloadTransportFailure e) => e.code, 'code', 'E_NOTFOUND')),
    );

    final HttpServer bad = await startServer(payload, status: 500);
    addTearDown(() => bad.close(force: true));
    final HttpRangeTransport t2 = HttpRangeTransport(
      resolver: (String key) async => <String>['http://127.0.0.1:${bad.port}/p1.jpg'],
    );
    addTearDown(t2.close);
    await expectLater(
      t2.fetchUnit('c', 0),
      throwsA(isA<DownloadTransportFailure>()
          .having((DownloadTransportFailure e) => e.code, 'code', 'E_NETWORK')),
    );
  });

  test('解析器只被问一次（同章 URL 缓存）', () async {
    final Uint8List payload = Uint8List.fromList(<int>[7, 8, 9]);
    final HttpServer server = await startServer(payload);
    addTearDown(() => server.close(force: true));
    int calls = 0;
    final HttpRangeTransport t = HttpRangeTransport(
      resolver: (String key) async {
        calls += 1;
        return <String>['http://127.0.0.1:${server.port}/p1.jpg'];
      },
    );
    addTearDown(t.close);
    await t.fetchUnit('c', 0);
    await t.fetchUnit('c', 0);
    expect(calls, 1);
  });
}
