/// fixture 服务器的路由层：契约第 4 节的全部路径 + 故障注入 + 分页。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'data.dart';
import 'faults.dart';
import 'png.dart';

/// 绑定端口并开始服务；[port] 为 0 时由系统分配随机端口（用返回的 `server.port` 取真实值）。
Future<HttpServer> serveMockServer(int port) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  server.serverHeader = 'park-mock-server';
  unawaited(_serveLoop(server));
  return server;
}

Future<void> _serveLoop(HttpServer server) async {
  await for (final request in server) {
    // 每个请求独立处理：delay=35000 的慢响应不会堵住其它请求（并发验证要用）。
    unawaited(_handle(request, server.port));
  }
}

Future<void> _handle(HttpRequest request, int boundPort) async {
  final response = request.response;
  response.headers.set('access-control-allow-origin', '*');
  // 注意：`headers.host` 会把端口吃掉，这里取原始 Host 头，缺失端口时补真实端口。
  final rawHost = request.headers.value(HttpHeaders.hostHeader);
  final localPort = request.connectionInfo?.localPort ?? boundPort;
  final authority = rawHost == null || rawHost.isEmpty
      ? '127.0.0.1:$localPort'
      : (rawHost.contains(':') ? rawHost : '$rawHost:$localPort');
  final origin = 'http://$authority';
  final uri = request.uri;
  final query = <String, String>{
    for (final entry in uri.queryParametersAll.entries)
      entry.key: entry.value.isEmpty ? '' : entry.value.first,
  };
  final faults = Faults.parse(query);

  try {
    if (faults.delayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: faults.delayMs));
    }
    if (faults.fail != null) {
      final status = faults.fail!;
      response.statusCode = status;
      response.headers.set('retry-after', '1');
      await _json(response, <String, Object?>{
        'code': 'E_BLOCKED',
        'message': 'injected failure: $status',
      }, status: status);
      return;
    }
    if (faults.badjson) {
      await _text(response, kBadJsonBody, contentType: 'application/json; charset=utf-8');
      return;
    }
    if (faults.oversize) {
      await _text(response, oversizeBodyFor(uri.path), contentType: 'application/json; charset=utf-8');
      return;
    }
    await _route(request, response, uri, query, origin);
  } catch (error) {
    try {
      await _json(response, <String, Object?>{
        'code': 'E_INTERNAL',
        'message': 'mock-server error: $error',
      }, status: 500);
    } catch (_) {
      // 连接已断，忽略。
    }
  }
}

Future<void> _route(
  HttpRequest request,
  HttpResponse response,
  Uri uri,
  Map<String, String> query,
  String origin,
) async {
  final segments = uri.pathSegments;
  if (segments.isEmpty) {
    return _json(response, <String, Object?>{
      'service': 'park-mock-server',
      'routes': <String>['/v1/feed', '/v1/search', '/v1/detail', '/v1/chapter', '/img/{work}/{n}.png', '/media/{video}/master.m3u8'],
    });
  }

  final head = segments[0];
  if (head == 'v1' && segments.length >= 2) {
    switch (segments[1]) {
      case 'feed':
        return _feed(response, query, origin);
      case 'search':
        return _search(response, query, origin);
      case 'detail':
        return _detail(response, query);
      case 'chapter':
        return _chapter(response, query, origin);
    }
  }
  if (head == 'img' && segments.length == 3 && segments[2].endsWith('.png')) {
    response.statusCode = 200;
    response.headers.set('content-type', 'image/png');
    response.headers.set('cache-control', 'public, max-age=600');
    response.contentLength = kPng1x1.length;
    response.add(kPng1x1);
    return response.close();
  }
  if (head == 'media' && segments.length == 3 && segments[2] == 'master.m3u8') {
    final workId = segments[1];
    return _text(
      response,
      _playlist(workId),
      contentType: 'application/vnd.apple.mpegurl; charset=utf-8',
    );
  }
  return _json(response, <String, Object?>{
    'code': 'E_NOTFOUND',
    'message': 'no such fixture route: ${uri.path}',
  }, status: 404);
}

Future<void> _feed(HttpResponse response, Map<String, String> query, String origin) async {
  final kind = (query['kind'] ?? 'comic').trim();
  final works = worksOfKind(kind);
  if (works == null) {
    return _json(response, <String, Object?>{
      'code': 'E_NOTFOUND',
      'message': 'unknown kind: $kind (expected comic / novel / video)',
    }, status: 404);
  }
  final page = _intParam(query, 'page', 1);
  final size = _intParam(query, 'size', kFeedPageSize);
  return _json(response, _pageOf(works, page, size, origin));
}

Future<void> _search(HttpResponse response, Map<String, String> query, String origin) async {
  final kind = (query['kind'] ?? 'comic').trim();
  final works = worksOfKind(kind);
  if (works == null) {
    return _json(response, <String, Object?>{
      'code': 'E_NOTFOUND',
      'message': 'unknown kind: $kind (expected comic / novel / video)',
    }, status: 404);
  }
  final q = (query['q'] ?? '').trim();
  final hits = <MockWork>[
    for (final work in works)
      if (matchesQuery(work, q)) work,
  ];
  final page = _intParam(query, 'page', 1);
  final size = _intParam(query, 'size', kSearchPageSize);
  return _json(response, _pageOf(hits, page, size, origin));
}

Future<void> _detail(HttpResponse response, Map<String, String> query) async {
  final id = (query['id'] ?? '').trim();
  if (id.isEmpty) {
    return _json(response, <String, Object?>{
      'code': 'E_NOTFOUND',
      'message': 'missing required query param: id',
    }, status: 404);
  }
  final work = workById(id);
  if (work == null) {
    return _json(response, <String, Object?>{
      'code': 'E_NOTFOUND',
      'message': 'unknown work id: $id',
    }, status: 404);
  }
  final chapters = <Map<String, Object?>>[
    for (final chapter in work.chapters) chapter.toJson(),
  ];
  return _json(response, <String, Object?>{
    'work': work.toJson(),
    'chapters': chapters,
  });
}

Future<void> _chapter(
  HttpResponse response,
  Map<String, String> query,
  String origin,
) async {
  final id = (query['id'] ?? '').trim();
  if (id.isEmpty) {
    return _json(response, <String, Object?>{
      'code': 'E_NOTFOUND',
      'message': 'missing required query param: id',
    }, status: 404);
  }
  final hit = chapterById(id);
  if (hit == null) {
    return _json(response, <String, Object?>{
      'code': 'E_NOTFOUND',
      'message': 'unknown chapter id: $id',
    }, status: 404);
  }
  final payload = absolutize(hit.chapter.payload, origin);
  if (payload is Map<String, Object?>) {
    return _json(response, payload);
  }
  return _json(response, <String, Object?>{'code': 'E_INTERNAL'}, status: 500);
}

/// 分页：`page` 从 1 起；`next` 为下一页页码，最后一页为 `null`。
Map<String, Object?> _pageOf(List<MockWork> works, int page, int size, String origin) {
  final safeSize = size <= 0 ? kFeedPageSize : size;
  final start = (page - 1) * safeSize;
  final items = <Map<String, Object?>>[];
  if (start >= 0 && start < works.length) {
    final end = math.min(start + safeSize, works.length);
    for (var i = start; i < end; i += 1) {
      final json = works[i].toJson();
      final abs = absolutize(json, origin);
      if (abs is Map<String, Object?>) items.add(abs);
    }
  }
  final hasMore = start + items.length < works.length && items.isNotEmpty;
  return <String, Object?>{
    'items': items,
    'next': hasMore ? '${page + 1}' : null,
  };
}

int _intParam(Map<String, String> query, String key, int fallback) {
  final raw = query[key];
  if (raw == null) return fallback;
  final parsed = int.tryParse(raw.trim());
  if (parsed == null || parsed < 1) return fallback;
  return parsed;
}

/// 只把 URL 类字段（url / cover / poster / src）的 `"/..."` 补成绝对地址。
const Set<String> _urlKeys = <String>{'url', 'cover', 'poster', 'src'};

Object? absolutize(Object? node, String origin) {
  if (node is Map<Object?, Object?>) {
    final out = <String, Object?>{};
    node.forEach((Object? key, Object? value) {
      final name = '$key';
      if (_urlKeys.contains(name) && value is String) {
        out[name] = _absUrl(value, origin);
      } else {
        out[name] = absolutize(value, origin);
      }
    });
    return out;
  }
  if (node is List<Object?>) {
    return <Object?>[for (final value in node) absolutize(value, origin)];
  }
  return node;
}

String _absUrl(String value, String origin) {
  if (value.startsWith('/')) return '$origin$value';
  return value;
}

/// 合法 m3u8：3 段、各 6 s。分片本身不提供（fixture 只验播放列表解析，不验解码）。
String _playlist(String workId) => <String>[
      '#EXTM3U',
      '#EXT-X-VERSION:3',
      '#EXT-X-TARGETDURATION:6',
      '#EXT-X-MEDIA-SEQUENCE:0',
      '#EXT-X-PLAYLIST-TYPE:VOD',
      for (var i = 0; i < 3; i += 1) ...<String>[
        '#EXTINF:6.000,',
        '/media/$workId/seg$i.ts',
      ],
      '#EXT-X-ENDLIST',
      '',
    ].join('\n');

Future<void> _json(HttpResponse response, Object? body, {int status = 200}) =>
    _text(response, jsonEncode(body), status: status, contentType: 'application/json; charset=utf-8');

Future<void> _text(
  HttpResponse response,
  String body, {
  int status = 200,
  required String contentType,
}) async {
  response.statusCode = status;
  response.headers.set('content-type', contentType);
  final bytes = utf8.encode(body);
  response.contentLength = bytes.length;
  response.add(bytes);
  await response.close();
}
