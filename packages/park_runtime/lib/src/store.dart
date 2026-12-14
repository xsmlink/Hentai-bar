/// 每源 KV `store`（`SPEC.md` 5.3 / 6，上限 1 MB）。
library;

import 'dart:convert';

import 'package:park_protocol/park_protocol.dart';

/// store 的落盘后端（生产由存储层实现；P1 用内存实现跑测试）。
abstract interface class StorePersistence {
  Future<Map<String, Object?>?> load(String sourceId);

  Future<void> save(String sourceId, Map<String, Object?> values);
}

/// 内存落盘（P1 默认；销毁实例后数据仍在，模拟「本地状态不丢」）。
class MemoryStorePersistence implements StorePersistence {
  final Map<String, Map<String, Object?>> _saved = <String, Map<String, Object?>>{};

  @override
  Future<Map<String, Object?>?> load(String sourceId) async =>
      _saved[sourceId] == null ? null : Map<String, Object?>.of(_saved[sourceId]!);

  @override
  Future<void> save(String sourceId, Map<String, Object?> values) async {
    _saved[sourceId] = Map<String, Object?>.of(values);
  }

  /// 已落盘的源 id（测试用）。
  Iterable<String> get savedSources => _saved.keys;
}

/// 单源的 KV 存储，按 UTF-8 JSON 字节计容量。
class SourceStore {
  SourceStore({
    required this.sourceId,
    Map<String, Object?>? initial,
    this.maxBytes = kMaxStoreBytes,
  }) : _values = <String, Object?>{...?initial};

  final String sourceId;

  /// 上限：1 MB（`kMaxStoreBytes`）。
  final int maxBytes;

  final Map<String, Object?> _values;

  /// 当前占用字节数。
  int get usedBytes => _bytesOf(_values);

  /// 全部键（按插入顺序）。
  List<String> get keys => List<String>.unmodifiable(_values.keys);

  /// 读一个键；不存在返回 `null`。
  Object? get(String key) => _values[key];

  /// 写一个键。总量超过 [maxBytes] 抛 `E_LIMIT`（不落半截）。
  void set(String key, Object? value) {
    if (key.isEmpty) {
      throw ParkError(ErrorCode.limit, 'store key must be a non-empty string',
          sourceKey: sourceId);
    }
    final Map<String, Object?> candidate = <String, Object?>{..._values, key: value};
    final int bytes = _bytesOf(candidate);
    if (bytes > maxBytes) {
      throw ParkError(
        ErrorCode.limit,
        'store exceeds ${_kb(maxBytes)} limit: would use ${_kb(bytes)}',
        sourceKey: sourceId,
      );
    }
    _values[key] = value;
  }

  /// 删除一个键；返回是否真的删掉了。
  bool remove(String key) => _values.remove(key) != null;

  /// 快照（落盘/测试用）。
  Map<String, Object?> snapshot() => Map<String, Object?>.of(_values);

  /// 清空（卸载源时用）。
  void clear() => _values.clear();

  int _bytesOf(Map<String, Object?> values) {
    try {
      return utf8.encode(jsonEncode(values)).length;
    } on JsonUnsupportedObjectError catch (error) {
      throw ParkError(
        ErrorCode.internal,
        'store value is not JSON-serializable: ${error.unsupportedObject.runtimeType}',
        sourceKey: sourceId,
      );
    }
  }

  String _kb(int bytes) => '${(bytes / 1024).toStringAsFixed(1)} KB';
}
