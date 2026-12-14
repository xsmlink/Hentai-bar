/// 小说排版与分页（`SPEC.md` 8.2「排版 / 分页 / 进度」）。
///
/// 这里是**纯估算**：不量字体、不开 canvas，只按字符宽度守恒近似折行，
/// 好让分页结果可单测、可缓存、渲染层只消费不重算。
/// 近似假设（写进 README）：
/// - 汉字（CJK）按 1.0 × 字号宽；
/// - ASCII 按 0.5 × 字号宽；
/// - 其余（emoji、符号）按 1.0 × 字号宽；
/// - 每行高度 = 行距 × 字号；段间距 = 段距(em) × 字号。
library;

import 'dart:math' as math;

import 'bigram.dart' show isCjkIdeograph;

/// 字号下限（`SPEC.md` 8.2：14–26）。
const double kMinFontSize = 14;

/// 字号上限。
const double kMaxFontSize = 26;

/// 行距下限（`SPEC.md` 8.2：1.4–2.0）。
const double kMinLineHeight = 1.4;

/// 行距上限。
const double kMaxLineHeight = 2.0;

/// 段距（em）默认 0.6（`SPEC.md` 8.2）。
const double kDefaultParagraphSpacingEm = 0.6;

/// 段距（em）上限，防止越界值撑爆一页。
const double kMaxParagraphSpacingEm = 2.0;

/// 一页覆盖的字符区间 `[startChar, endChar)`。
///
/// 区间左闭右开，且相邻页首尾相接（第 i 页的 `endChar` == 第 i+1 页的 `startChar`，
/// 末页 `endChar` == 文本长度），所以任意 `charOffset` 都能唯一落到一页。
class PageSlice {
  const PageSlice({required this.startChar, required this.endChar});

  final int startChar;
  final int endChar;

  int get length => endChar - startChar;

  /// 偏移是否落本页（右开区间；末页需由调用方自行夹取）。
  bool contains(int charOffset) =>
      charOffset >= startChar && charOffset < endChar;

  @override
  bool operator ==(Object other) =>
      other is PageSlice &&
      other.startChar == startChar &&
      other.endChar == endChar;

  @override
  int get hashCode => Object.hash(startChar, endChar);

  @override
  String toString() => 'PageSlice($startChar, $endChar)';
}

/// 排版参数。字段全部是逻辑像素 / 倍数，不含平台细节。
class NovelLayout {
  const NovelLayout({
    required this.fontSize,
    required this.pageWidth,
    required this.pageHeight,
    this.lineHeight = 1.6,
    this.paragraphSpacingEm = kDefaultParagraphSpacingEm,
    this.marginH = 16,
    this.marginV = 16,
  });

  /// 夹到合法区间后的参数（字号 14–26、行距 1.4–2.0、段距 0–2em、页宽页高为正）。
  ///
  /// `paginate` 内部也会走一遍夹取，所以直接传越界值也不会算崩；
  /// 设置页 UI 需要显示「实际生效值」时调用这个 factory。
  factory NovelLayout.clamped({
    required double fontSize,
    required double pageWidth,
    required double pageHeight,
    double lineHeight = 1.6,
    double paragraphSpacingEm = kDefaultParagraphSpacingEm,
    double marginH = 16,
    double marginV = 16,
  }) {
    final double f = _finite(fontSize, kMinFontSize).clamp(kMinFontSize, kMaxFontSize).toDouble();
    final double lh = _finite(lineHeight, 1.6).clamp(kMinLineHeight, kMaxLineHeight).toDouble();
    final double ps = _finite(paragraphSpacingEm, kDefaultParagraphSpacingEm)
        .clamp(0.0, kMaxParagraphSpacingEm)
        .toDouble();
    final double w = math.max(f, _finite(pageWidth, 320));
    final double h = math.max(f, _finite(pageHeight, 640));
    final double mh = _finite(marginH, 16).clamp(0.0, math.max(0.0, w / 2 - f)).toDouble();
    final double mv = _finite(marginV, 16).clamp(0.0, math.max(0.0, h / 2 - f)).toDouble();
    return NovelLayout(
      fontSize: f,
      lineHeight: lh,
      paragraphSpacingEm: ps,
      pageWidth: w,
      pageHeight: h,
      marginH: mh,
      marginV: mv,
    );
  }

  /// 字号（px），合法区间 14–26。
  final double fontSize;

  /// 行距倍数，合法区间 1.4–2.0。
  final double lineHeight;

  /// 段距（em）。
  final double paragraphSpacingEm;

  /// 页宽（逻辑像素）。
  final double pageWidth;

  /// 页高（逻辑像素）。
  final double pageHeight;

  /// 左右页边距。
  final double marginH;

  /// 上下页边距。
  final double marginV;

  /// 正文可用宽度，至少 1。
  double get contentWidth => math.max(1.0, pageWidth - 2 * marginH);

  /// 正文可用高度，至少 1。
  double get contentHeight => math.max(1.0, pageHeight - 2 * marginV);

  /// 单行高度（px）。
  double get lineHeightPx => lineHeight * fontSize;

  /// 段间距（px）。
  double get paragraphSpacingPx => paragraphSpacingEm * fontSize;

  NovelLayout copyWith({
    double? fontSize,
    double? lineHeight,
    double? paragraphSpacingEm,
    double? pageWidth,
    double? pageHeight,
    double? marginH,
    double? marginV,
  }) =>
      NovelLayout(
        fontSize: fontSize ?? this.fontSize,
        lineHeight: lineHeight ?? this.lineHeight,
        paragraphSpacingEm: paragraphSpacingEm ?? this.paragraphSpacingEm,
        pageWidth: pageWidth ?? this.pageWidth,
        pageHeight: pageHeight ?? this.pageHeight,
        marginH: marginH ?? this.marginH,
        marginV: marginV ?? this.marginV,
      );

  /// 分页缓存的 key：`SPEC.md` 8.2「按「章节 + 排版参数」做 key」。
  ///
  /// 纯字符串，不碰存储；渲染层拿到 key 再自己做 map/LRU。
  String paginationCacheKey(String chapterId) => '$chapterId|'
      'f:${_fmt(fontSize)}|l:${_fmt(lineHeight)}|p:${_fmt(paragraphSpacingEm)}|'
      'w:${_fmt(pageWidth)}x${_fmt(pageHeight)}|'
      'm:${_fmt(marginH)}x${_fmt(marginV)}';

  @override
  String toString() => 'NovelLayout(fontSize: $fontSize, lineHeight: $lineHeight, '
      'paragraphSpacingEm: $paragraphSpacingEm, page: $pageWidth x $pageHeight, '
      'margin: $marginH x $marginV)';
}

/// 按字符宽度估算把 [text] 分页（`SPEC.md` 8.2「分页」「进度」）。
///
/// 保证：
/// 1. 不切坏代理对（不拆 emoji / 生僻字），也不拆 ZWJ 组合与组合附加符；
/// 2. 页尾优先落在段落边界（换行处），段落放得下时不会为了填满而切开它；
/// 3. 相邻页首尾相接，末页 `endChar == text.length`；
/// 4. 空文本 / 纯空白 → 0 页；超长单段自动分页。
///
/// 段落分隔符是 `\n`（`\r\n` 的 `\r` 算在上一页里）；空行不单独成行。
List<PageSlice> paginate(String text, NovelLayout layout) {
  if (text.isEmpty) return const <PageSlice>[];
  final NovelLayout l = NovelLayout.clamped(
    fontSize: layout.fontSize,
    lineHeight: layout.lineHeight,
    paragraphSpacingEm: layout.paragraphSpacingEm,
    pageWidth: layout.pageWidth,
    pageHeight: layout.pageHeight,
    marginH: layout.marginH,
    marginV: layout.marginV,
  );

  final List<_Line> lines = _wrap(text, l);
  if (lines.isEmpty) return const <PageSlice>[];

  final double lineCost = l.lineHeightPx;
  final double paraCost = l.paragraphSpacingPx;
  final double budget = l.contentHeight;

  // 第一步：贪心装页，记下每页的行区间（行号左闭右开）。
  final rows = <(int, int)>[];
  var cursor = 0;
  while (cursor < lines.length) {
    final int first = cursor;
    var height = 0.0;
    var i = cursor;
    while (i < lines.length) {
      final bool needsGap = height > 0 && lines[i].startsParagraph;
      final double cost = lineCost + (needsGap ? paraCost : 0);
      if (height > 0 && height + cost > budget) break;
      height += cost;
      i++;
    }
    var end = i;
    // 第二步：页尾优先回退到段落边界（至少保留本页第一行，避免死循环）。
    if (end < lines.length) {
      var k = end - 1;
      while (k > first && !lines[k].endsParagraph) {
        k--;
      }
      if (lines[k].endsParagraph) end = k + 1;
    }
    rows.add((first, end));
    cursor = end;
  }

  // 第三步：页界转字符偏移，并让相邻页首尾相接。
  final pages = <PageSlice>[];
  for (var p = 0; p < rows.length; p++) {
    final int start = lines[rows[p].$1].startChar;
    final int nextStart =
        p + 1 < rows.length ? lines[rows[p + 1].$1].startChar : text.length;
    pages.add(PageSlice(startChar: start, endChar: nextStart));
  }
  return pages;
}

/// `charOffset` 落在第几页（`SPEC.md` 8.2「进度记 chapterId + charOffset」）。
///
/// 换字号重排后，同一个 `charOffset` 仍落到「包含它」的那一页，进度不丢。
/// 偏移 ≤ 首页起点返回 0；超出末页返回末页序号；空页表返回 0。
int pageOfOffset(List<PageSlice> pages, int charOffset) {
  if (pages.isEmpty) return 0;
  if (charOffset <= pages.first.startChar) return 0;
  var lo = 0;
  var hi = pages.length - 1;
  while (lo < hi) {
    final int mid = (lo + hi + 1) >> 1;
    if (pages[mid].startChar <= charOffset) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo;
}

/// 把外部偏移夹进 `[0, text.length]`，并退到字符簇边界（不落在代理对中间）。
///
/// 进度从数据库 / 同步回来时先过这一道，避免半个 emoji 让渲染层崩。
int clampOffset(String text, int charOffset) {
  if (text.isEmpty) return 0;
  var offset = charOffset.clamp(0, text.length);
  if (offset > 0 && offset < text.length) {
    final int unit = text.codeUnitAt(offset);
    if (_isLowSurrogate(unit)) offset -= 1;
  }
  return offset;
}

/// 一个字符簇：从 [startChar] 到 [endChar]（右开），排版不可拆。
class _Cluster {
  const _Cluster(this.startChar, this.endChar, this.width);

  final int startChar;
  final int endChar;
  final double width;
}

/// 一行：字符区间 + 段落归属。
class _Line {
  const _Line({
    required this.startChar,
    required this.endChar,
    required this.startsParagraph,
    required this.endsParagraph,
  });

  final int startChar;
  final int endChar;
  final bool startsParagraph;
  final bool endsParagraph;
}

List<_Line> _wrap(String text, NovelLayout layout) {
  final List<_Line> lines = <_Line>[];
  final double limit = layout.contentWidth;
  final double fontSize = layout.fontSize;

  // 先切段（`\n` 为界），再逐段折行。
  var from = 0;
  while (from <= text.length) {
    final int nl = text.indexOf('\n', from);
    var to = nl < 0 ? text.length : nl;
    if (to > from && text.codeUnitAt(to - 1) == 0x0D) to -= 1; // \r\n
    final List<_Cluster> clusters =
        _isBlank(text, from, to) ? const <_Cluster>[] : _clusters(text, from, to, fontSize);
    if (clusters.isNotEmpty) {
      var lineStart = clusters.first.startChar;
      var width = 0.0;
      var hasContent = false;
      var firstLine = true;
      for (final cluster in clusters) {
        if (hasContent && width + cluster.width > limit) {
          lines.add(_Line(
            startChar: lineStart,
            endChar: cluster.startChar,
            startsParagraph: firstLine,
            endsParagraph: false,
          ));
          firstLine = false;
          lineStart = cluster.startChar;
          width = 0;
        }
        width += cluster.width;
        hasContent = true;
      }
      lines.add(_Line(
        startChar: lineStart,
        endChar: to,
        startsParagraph: firstLine,
        endsParagraph: true,
      ));
    }
    if (nl < 0) break;
    from = nl + 1;
  }
  return lines;
}

/// `[from, to)` 是否只有空白（空段落不单独成行，也就不占页高）。
bool _isBlank(String text, int from, int to) {
  for (var i = from; i < to; i++) {
    final int unit = text.codeUnitAt(i);
    if (unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D ||
        unit == 0x0B || unit == 0x0C || unit == 0xA0 || unit == 0x3000) {
      continue;
    }
    return false;
  }
  return true;
}

/// 把 `[from, to)` 拆成字符簇：基字符 + 紧跟的组合符/变体选择符/ZWJ 序列。
List<_Cluster> _clusters(String text, int from, int to, double fontSize) {
  final out = <_Cluster>[];
  var offset = from;
  while (offset < to) {
    final int start = offset;
    final int rune = _runeAt(text, offset);
    offset += _runeLength(rune);
    var glue = rune == 0x200D; // 基字符本身是 ZWJ（异常输入）也要接住后继
    while (offset < to) {
      final int next = _runeAt(text, offset);
      if (!glue && !_isZeroWidth(next)) break;
      glue = next == 0x200D;
      offset += _runeLength(next);
    }
    out.add(_Cluster(start, offset, _charWidth(rune, fontSize)));
  }
  return out;
}

/// 单字符宽度（px）：近似假设见库注释。
double _charWidth(int rune, double fontSize) {
  if (isCjkIdeograph(rune)) return fontSize;
  if (rune < 0x80) return fontSize * 0.5;
  return fontSize; // emoji / 全角符号 / 其它文字，按全宽估
}

/// 读 `offset` 处的一个码位（代理对合成一个，不拆）。
int _runeAt(String text, int offset) {
  final int unit = text.codeUnitAt(offset);
  if (unit >= 0xD800 && unit <= 0xDBFF && offset + 1 < text.length) {
    final int low = text.codeUnitAt(offset + 1);
    if (_isLowSurrogate(low)) {
      return 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00);
    }
  }
  return unit;
}

int _runeLength(int rune) => rune > 0xFFFF ? 2 : 1;

bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

bool _isZeroWidth(int rune) {
  if (rune == 0x200D) return true; // ZWJ
  if (rune == 0xFE0E || rune == 0xFE0F) return true; // 变体选择符
  if (rune >= 0xE0100 && rune <= 0xE01EF) return true; // 变体选择符补充
  if (rune >= 0x0300 && rune <= 0x036F) return true; // 组合附加符
  if (rune >= 0x1AB0 && rune <= 0x1AFF) return true;
  if (rune >= 0x1DC0 && rune <= 0x1DFF) return true;
  if (rune >= 0x20D0 && rune <= 0x20FF) return true;
  if (rune >= 0xFE20 && rune <= 0xFE2F) return true;
  return false;
}

double _finite(double value, double fallback) => value.isFinite ? value : fallback;

String _fmt(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();
