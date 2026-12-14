/// 源日志环形缓冲（`SPEC.md` 6：最近 200 条，设置页可导出）。
library;

import 'dart:collection';

/// 一条源日志。
class SourceLogEntry {
  const SourceLogEntry({
    required this.at,
    required this.level,
    required this.message,
  });

  final DateTime at;

  /// `debug` / `info` / `warn` / `error`。
  final String level;

  final String message;

  /// 导出用的单行格式：`2026-01-01T00:00:00.000Z  info  message`。
  String toLine() => '${at.toUtc().toIso8601String()}  $level  $message';

  @override
  String toString() => toLine();
}

/// 单源环形缓冲：满了丢最旧的，容量默认 200。
class SourceLogBuffer {
  SourceLogBuffer({this.capacity = 200});

  /// 环形容量。
  final int capacity;

  final Queue<SourceLogEntry> _entries = Queue<SourceLogEntry>();

  /// 单条消息的软上限（字符），超出截断，防止插件刷爆缓冲。
  static const int maxMessageChars = 2000;

  /// 全部条目（旧 → 新）。
  List<SourceLogEntry> get entries => List<SourceLogEntry>.unmodifiable(_entries);

  int get length => _entries.length;

  /// 写一条。级别不在白名单内按 `info` 记。
  void add(DateTime at, String level, String message) {
    final String normalized = switch (level.toLowerCase()) {
      'debug' || 'info' || 'warn' || 'error' => level.toLowerCase(),
      _ => 'info',
    };
    final String text = message.length > maxMessageChars
        ? '${message.substring(0, maxMessageChars)}…'
        : message;
    _entries.addLast(SourceLogEntry(at: at, level: normalized, message: text));
    while (_entries.length > capacity) {
      _entries.removeFirst();
    }
  }

  /// 导出为纯文本（设置页「导出日志」用）。
  String export() => _entries.map((SourceLogEntry e) => e.toLine()).join('\n');

  void clear() => _entries.clear();
}
