/// 磁盘命名规范：CBZ 导出文件名与图片缓存路径（`SPEC.md` 8.1 第 6 / 8 条）。
///
/// 只做字符串清洗与拼接，不碰文件系统；调用方拿结果直接 `File(...)`。
library;

/// 单段标题的最大字符数（按 Unicode 码位计，不拆代理对）。
const int kMaxNameSegmentChars = 80;

/// 空标题的回退值。
const String kFallbackName = '未命名';

/// 文件系统里必须去掉的字符：`/ \ : * ? " < > |` 以及全部控制字符。
///
/// 用码位判断而不是黑名单字符串，避免某些平台上大小写/归一化差异。
bool _isIllegal(int rune) {
  if (rune < 0x20 || rune == 0x7F) return true; // 控制字符
  switch (rune) {
    case 0x2F: // /
    case 0x5C: // \
    case 0x3A: // :
    case 0x2A: // *
    case 0x3F: // ?
    case 0x22: // "
    case 0x3C: // <
    case 0x3E: // >
    case 0x7C: // |
      return true;
  }
  return false;
}

bool _isSpace(int rune) =>
    rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D ||
    rune == 0x0B || rune == 0x0C || rune == 0x3000 || rune == 0xA0;

bool _isDot(int rune) => rune == 0x2E; // '.'

/// 单段清洗：去非法字符 → 空白折叠为单个半角空格 → 去首尾点/空格 → 截断到 [kMaxNameSegmentChars] 码位。
///
/// 全部非法字符被去掉后可能变空，调用方决定回退值。
String sanitizeNameSegment(String raw, {int maxChars = kMaxNameSegmentChars}) {
  final buffer = StringBuffer();
  var pendingSpace = false;
  for (final rune in raw.runes) {
    if (_isIllegal(rune)) continue;
    if (_isSpace(rune)) {
      pendingSpace = true;
      continue;
    }
    if (pendingSpace && buffer.isNotEmpty) buffer.write(' ');
    pendingSpace = false;
    buffer.writeCharCode(rune);
  }
  var cleaned = buffer.toString();
  // 去首尾的点与空格（Win/Android 都讨厌以点开头的隐藏文件名与结尾空格）。
  cleaned = _trimEnds(cleaned);
  final runes = cleaned.runes.toList(growable: false);
  if (runes.length > maxChars) {
    cleaned = _trimEnds(String.fromCharCodes(runes.sublist(0, maxChars)));
  }
  return cleaned;
}

/// 导出 CBZ 的文件名：`<作品名> - <章节名>.cbz`（`SPEC.md` 8.1 第 8 条）。
///
/// 两段各自清洗、各自截断到 [kMaxNameSegmentChars] 码位（扩展名不受影响）；
/// 清洗后为空的段回退为 [kFallbackName]。
String cbzFileName(String workTitle, String chapterTitle) {
  final work = _segmentOrFallback(workTitle);
  final chapter = _segmentOrFallback(chapterTitle);
  return '$work - $chapter.cbz';
}

/// 图片缓存路径：`sourceId/workId/chapterId/page`（`SPEC.md` 8.1 第 6 条）。
///
/// 段内做与 [cbzFileName] 相同的清洗（所以源里的 id 带 `/` 也不会穿越目录）；
/// 负数页号夹到 0。返回相对路径，不带扩展名，由调用方补 `.img` 之类或直接按魔数嗅探。
String cachePath({
  required String sourceId,
  required String workId,
  required String chapterId,
  required int page,
}) {
  final parts = <String>[
    _segmentOrFallback(sourceId),
    _segmentOrFallback(workId),
    _segmentOrFallback(chapterId),
    '${page < 0 ? 0 : page}',
  ];
  return parts.join('/');
}

String _segmentOrFallback(String raw) {
  final cleaned = sanitizeNameSegment(raw);
  return cleaned.isEmpty ? kFallbackName : cleaned;
}

String _trimEnds(String value) {
  final runes = value.runes.toList(growable: false);
  var start = 0;
  var end = runes.length;
  while (start < end && (_isDot(runes[start]) || _isSpace(runes[start]))) {
    start++;
  }
  while (end > start && (_isDot(runes[end - 1]) || _isSpace(runes[end - 1]))) {
    end--;
  }
  if (start == 0 && end == runes.length) return value;
  return String.fromCharCodes(runes.sublist(start, end));
}
