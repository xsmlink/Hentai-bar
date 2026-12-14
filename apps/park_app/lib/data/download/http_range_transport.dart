import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'download_transport.dart';

/// 每章每单元对应的下载地址（由内容会话解析：漫画章 → 每页 URL）。
typedef UnitUrlResolver = Future<List<String>> Function(String chapterKey);

/// 真实下载传输：按 `Range` 请求分单元字节，断点续传就是带 `fromByte` 再来一次。
///
/// 队列只认「单元 = 一页/一段/一分片」，不关心 URL 从哪来——[resolver] 负责把
/// `chapterKey` 变成地址列表（缓存由调用方决定）。失败一律转成
/// [DownloadTransportFailure]（人话 + 可选码），队列据此决定重试。
class HttpRangeTransport implements DownloadTransport {
  HttpRangeTransport({
    required this.resolver,
    this.unitSizeBytes = 256 * 1024,
    this.timeout = const Duration(seconds: 30),
    HttpClient? client,
  }) : _client = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 15));

  final UnitUrlResolver resolver;

  @override
  final int unitSizeBytes;

  final Duration timeout;
  final HttpClient _client;

  final Map<String, List<String>> _urlCache = <String, List<String>>{};

  Future<List<String>> _urlsOf(String chapterKey) async {
    final List<String>? cached = _urlCache[chapterKey];
    if (cached != null) return cached;
    final List<String> urls = await resolver(chapterKey);
    _urlCache[chapterKey] = urls;
    return urls;
  }

  @override
  Future<TransportChunk> fetchUnit(String chapterKey, int unit, {int fromByte = 0}) async {
    final List<String> urls = await _urlsOf(chapterKey);
    if (unit < 0 || unit >= urls.length) {
      throw const DownloadTransportFailure('这一章没有这一页', code: 'E_NOTFOUND');
    }
    final Uri uri = Uri.parse(urls[unit]);
    try {
      final HttpClientRequest req = await _client.getUrl(uri);
      req.headers.set(HttpHeaders.rangeHeader, 'bytes=$fromByte-');
      final HttpClientResponse res = await req.close().timeout(timeout);
      if (res.statusCode != 200 && res.statusCode != 206) {
        throw DownloadTransportFailure('下载失败：HTTP ${res.statusCode}', code: 'E_NETWORK');
      }
      final BytesBuilder builder = BytesBuilder(copy: false);
      await for (final List<int> chunk in res.timeout(timeout)) {
        builder.add(chunk);
      }
      // 响应体已读到底：这一单元就完成了（206 是续传片段，200 是不支持 Range 的全量）
      return TransportChunk(bytes: builder.takeBytes(), complete: true);
    } on DownloadTransportFailure {
      rethrow;
    } on TimeoutException {
      throw const DownloadTransportFailure('下载超时', code: 'E_TIMEOUT');
    } on SocketException catch (e) {
      throw DownloadTransportFailure('网络不可达：${e.message}', code: 'E_NETWORK');
    } catch (e) {
      throw DownloadTransportFailure('下载出错：$e', code: 'E_NETWORK');
    }
  }

  void close() => _client.close(force: true);
}
