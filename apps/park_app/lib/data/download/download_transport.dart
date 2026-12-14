/// 下载传输层抽象 + 假实现（`SPEC.md` 8.1；P3-c 非目标：真实网络下载）。
///
/// 传输层只认「按单元取字节」：
/// - 一个「单元」= 漫画一页 / 小说一段 / 视频一分片，队列只数单元；
/// - 支持从任意字节偏移继续要（断点续传），服务端 `Range` 语义在这里抽象成
///   `fromByte`，假实现用它来验证「重启后从断点接着下」；
/// - 失败只抛 [DownloadTransportFailure]（人话 + 可选码），不认识 SQLite / UI。
library;

import 'dart:typed_data';

/// 一次传输失败。
class DownloadTransportFailure implements Exception {
  const DownloadTransportFailure(this.message, {this.code});

  /// 给用户看的一句话（不暴露协议错误码）。
  final String message;

  /// 给日志/诊断看的码（`E_NETWORK` / `E_TIMEOUT` …）。
  final String? code;

  @override
  String toString() =>
      'DownloadTransportFailure(${code ?? '-'}): $message';
}

/// 一次请求的结果。
class TransportChunk {
  const TransportChunk({required this.bytes, required this.complete});

  /// 本次读到的字节（可以比单元短：连接中途断了就给到断点为止）。
  final Uint8List bytes;

  /// 该单元是否已经取完。
  final bool complete;
}

/// 传输层。
abstract interface class DownloadTransport {
  /// 单元的标称字节数。进度折算（`downloads.bytes` → 已完成单元数）用它。
  int get unitSizeBytes;

  /// 取 [chapterKey] 第 [unit] 个单元从 [fromByte] 起的剩余字节。
  Future<TransportChunk> fetchUnit(
    String chapterKey,
    int unit, {
    int fromByte = 0,
  });
}

/// 假传输：内容确定性（同一 unit 永远同样的字节），可注入失败与中断。
///
/// [`failures`]：`unit → 还要失败几次`；[`cutAfterBytes`]：`unit → 首次请求只给这么多
/// 字节就断`（第二次带着 `fromByte` 再来就能拿完，用来验证断点续传）。
class FakeDownloadTransport implements DownloadTransport {
  FakeDownloadTransport({
    this.unitSizeBytes = 4096,
    Map<int, int> failures = const <int, int>{},
    Map<int, int> cutAfterBytes = const <int, int>{},
  })  : _failuresLeft = Map<int, int>.of(failures),
        _cutsLeft = Map<int, int>.of(cutAfterBytes);

  @override
  final int unitSizeBytes;

  final Map<int, int> _failuresLeft;
  final Map<int, int> _cutsLeft;

  /// 请求日志，按发生顺序。测试据此断言「从断点续传」而不是从头重下。
  final List<({int unit, int fromByte})> requests = <({int unit, int fromByte})>[];

  /// 所有被请求过的 `(unit, fromByte)`。
  List<({int unit, int fromByte})> get log =>
      List<({int unit, int fromByte})>.unmodifiable(requests);

  @override
  Future<TransportChunk> fetchUnit(
    String chapterKey,
    int unit, {
    int fromByte = 0,
  }) async {
    requests.add((unit: unit, fromByte: fromByte));

    final int failures = _failuresLeft[unit] ?? 0;
    if (failures > 0) {
      _failuresLeft[unit] = failures - 1;
      throw DownloadTransportFailure(
        '网络不稳定，这一页没下下来',
        code: 'E_NETWORK',
      );
    }

    final Uint8List full = _bytesOf(chapterKey, unit);
    final int offset = fromByte < 0 ? 0 : (fromByte > full.length ? full.length : fromByte);
    final Uint8List available = Uint8List.sublistView(full, offset);

    final int cut = _cutsLeft[unit] ?? 0;
    if (cut > 0 && cut < available.length) {
      _cutsLeft[unit] = 0; // 只断一次，模拟「第二次就通了」
      return TransportChunk(
        bytes: Uint8List.fromList(available.sublist(0, cut)),
        complete: false,
      );
    }

    return TransportChunk(
      bytes: Uint8List.fromList(available),
      complete: offset + available.length >= full.length,
    );
  }

  /// 确定性内容：JPEG 魔数起头 + 由 (chapterKey, unit) 派生的填充字节。
  Uint8List _bytesOf(String chapterKey, int unit) {
    final Uint8List bytes = Uint8List(unitSizeBytes);
    final int seed = chapterKey.hashCode ^ (unit * 2654435761);
    for (int i = 0; i < bytes.length; i++) {
      bytes[i] = (seed + i * 31 + unit) & 0xFF;
    }
    if (bytes.length >= 4) {
      bytes[0] = 0xFF; // JPEG SOI
      bytes[1] = 0xD8;
      bytes[2] = 0xFF;
      bytes[3] = 0xE0;
    }
    return bytes;
  }
}
