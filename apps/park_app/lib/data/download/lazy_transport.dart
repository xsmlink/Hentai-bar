import 'dart:typed_data';

import 'download_transport.dart';

/// 可后置注入的传输层：库里先建队列（要 transport），
/// 而真实传输依赖「内容会话」，会话又要在读到设置之后才能建，于是这里做一次桥接。
///
/// 没注入 delegate 时行为等同 [FakeDownloadTransport]（保证首启不崩）；
/// 注入后立刻走真实 HTTP 下载。
class LazyDownloadTransport implements DownloadTransport {
  DownloadTransport? delegate;

  final FakeDownloadTransport _fallback = FakeDownloadTransport();

  bool get isReal => delegate != null;

  @override
  int get unitSizeBytes => delegate?.unitSizeBytes ?? _fallback.unitSizeBytes;

  @override
  Future<TransportChunk> fetchUnit(String chapterKey, int unit, {int fromByte = 0}) {
    final DownloadTransport? inner = delegate;
    return inner == null
        ? _fallback.fetchUnit(chapterKey, unit, fromByte: fromByte)
        : inner.fetchUnit(chapterKey, unit, fromByte: fromByte);
  }

  /// 便捷方法：给需要 Uint8List 的调用方（队列只读 bytes）。
  static Uint8List bytesOf(TransportChunk chunk) => chunk.bytes;
}
