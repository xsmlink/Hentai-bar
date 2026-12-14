import 'dart:collection';

import 'package:park_media/park_media.dart' show CropInsets;

import 'image_limits.dart';

/// 一条缓存记录：解码尺寸与已算好的裁边量（切换裁白边开关时不用重新解码）。
class CachedImage {
  const CachedImage({
    required this.key,
    required this.width,
    required this.height,
    required this.bytes,
    required this.insets,
    required this.sliceCount,
  });

  final String key;
  final int width;
  final int height;

  /// 解码后占用的字节数。
  final int bytes;

  /// 裁白边开关打开时的裁切量；关闭时按 0 处理。
  final CropInsets insets;

  /// 这张图切了几片（>4000 px 时 >1）。
  final int sliceCount;

  @override
  String toString() =>
      'CachedImage($key, ${width}x$height, $bytes B, slices=$sliceCount)';
}

/// 图片缓存接口（`SPEC.md` 8.1 第 6 条：按 sourceId/workId/chapterId/page 落盘，LRU 2 GB）。
///
/// 真实实现是磁盘缓存；这里先给内存 LRU，接口不变，换实现不动调用方。
abstract interface class MediaImageCache {
  CachedImage? get(String key);
  void put(CachedImage value);
  void clear();

  /// 当前占用的字节数。
  int get bytesUsed;
}

/// 内存 LRU：按 [budgetBytes] 淘汰最久未用的条目。
class MemoryLruImageCache implements MediaImageCache {
  MemoryLruImageCache({this.budgetBytes = kDefaultImageCacheBytes});

  final int budgetBytes;
  final LinkedHashMap<String, CachedImage> _entries =
      LinkedHashMap<String, CachedImage>();

  int _hits = 0;
  int _misses = 0;
  int _evictions = 0;

  int get hits => _hits;
  int get misses => _misses;
  int get evictions => _evictions;
  int get length => _entries.length;

  @override
  int get bytesUsed {
    int total = 0;
    for (final CachedImage entry in _entries.values) {
      total += entry.bytes;
    }
    return total;
  }

  @override
  CachedImage? get(String key) {
    final CachedImage? found = _entries.remove(key);
    if (found == null) {
      _misses += 1;
      return null;
    }
    _entries[key] = found; // 移到队尾：最近使用
    _hits += 1;
    return found;
  }

  @override
  void put(CachedImage value) {
    _entries.remove(value.key);
    _entries[value.key] = value;
    // 单条就超过预算时直接丢弃，避免永久抖动。
    if (value.bytes > budgetBytes) {
      _entries.remove(value.key);
      _evictions += 1;
      return;
    }
    while (bytesUsed > budgetBytes && _entries.isNotEmpty) {
      _entries.remove(_entries.keys.first);
      _evictions += 1;
    }
  }

  @override
  void clear() {
    _entries.clear();
  }
}
