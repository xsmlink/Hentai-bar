/// FTS5 中文检索的 bigram 切分（`SPEC.md` 16 章「FTS5 中文」/ 17 章 D8、9.2 `works_fts`）。
///
/// 写入侧与查询侧必须用同一套切分，否则中文搜不到：
/// `works_fts` 用 `tokenize='unicode61'`，它把一整串汉字当成一个 token，
/// 所以写索引前先按相邻两字切开，查询时也切，再用短语（phrase）匹配。
library;

/// 单条 FTS 查询里最多拼进多少个短语。
///
/// `ftsQuery` 用 `AND` 连接，短语越多约束越紧；超长输入（粘贴整段文字）
/// 切出来可能上万条，既无用又会撞 SQLite 的表达式深度上限。上限之外的词直接丢弃。
const int kMaxFtsTerms = 64;

/// 是否为 CJK 统一表意文字（含扩展 A/B+、兼容区、〇）。
///
/// 只认「汉字」：标点、假名、谚文、全角字母都不算，见了就当分隔符。
bool isCjkIdeograph(int rune) {
  if (rune >= 0x4E00 && rune <= 0x9FFF) return true; // CJK Unified Ideographs
  if (rune >= 0x3400 && rune <= 0x4DBF) return true; // Extension A
  if (rune >= 0x20000 && rune <= 0x3FFFF) return true; // Extension B–H
  if (rune >= 0xF900 && rune <= 0xFAFF) return true; // 兼容表意文字
  if (rune == 0x3007) return true; // 〇
  return false;
}

bool _isAsciiAlnum(int rune) =>
    (rune >= 0x30 && rune <= 0x39) || // 0-9
    (rune >= 0x41 && rune <= 0x5A) || // A-Z
    (rune >= 0x61 && rune <= 0x7A); // a-z

/// 把文本切成 FTS5 索引词（写入侧）。
///
/// 规则（`SPEC.md` 16 章）：
/// - 连续的汉字：按相邻两字切（`深空拾荒者` → `深空` `空拾` `拾荒` `荒者`）；
/// - 孤立的单个汉字：整字输出（否则这个字在索引里根本不存在）；
/// - 连续的 ASCII 字母数字：整体保留并小写（`Hello` → `hello`，`A1` → `a1`）；
/// - 其余一切（空白、标点、全角标点、emoji、全角数字）都是分隔符，不上词。
///
/// 不抛异常：任意 Unicode 输入都只是「切多切少」的差别。emoji 会切断汉字串，
/// 所以 `深😀空` 得到 `深` 与 `空`，不会产生跨越 emoji 的假词。
List<String> bigrams(String text) {
  final out = <String>[];
  // 当前游程：汉字用 rune 列表，ASCII 字母数字用码位列表（都可安全还原成字符串）。
  var cjkRun = <int>[];
  var asciiRun = <int>[];

  void flushCjk() {
    if (cjkRun.isEmpty) return;
    if (cjkRun.length == 1) {
      out.add(String.fromCharCode(cjkRun.first));
    } else {
      for (var i = 0; i + 1 < cjkRun.length; i++) {
        out.add(String.fromCharCodes(<int>[cjkRun[i], cjkRun[i + 1]]));
      }
    }
    cjkRun = <int>[];
  }

  void flushAscii() {
    if (asciiRun.isEmpty) return;
    out.add(String.fromCharCodes(asciiRun));
    asciiRun = <int>[];
  }

  for (final rune in text.runes) {
    if (isCjkIdeograph(rune)) {
      flushAscii();
      cjkRun.add(rune);
    } else if (_isAsciiAlnum(rune)) {
      flushCjk();
      // ASCII 只有小写/大写两段，`+ 32` 即小写化，避免 toLowerCase 的区域性行为。
      asciiRun.add(rune >= 0x41 && rune <= 0x5A ? rune + 0x20 : rune);
    } else {
      flushCjk();
      flushAscii();
    }
  }
  flushCjk();
  flushAscii();
  return out;
}

/// 把用户输入翻成 FTS5 查询串（查询侧，与 [bigrams] 同一套切分）。
///
/// `深空拾荒` → `"深空" AND "空拾" AND "拾荒"`；
/// 单字 `深` → `"深"*`（前缀匹配，才能命中以它开头的 bigram `深空`）；
/// 空输入 / 全是标点 → 空串（调用方此时不该查 FTS，直接返回空结果）。
///
/// 去重且保持首次出现顺序；词数上限 [kMaxFtsTerms]。
/// 每条都是带引号的短语，ASCII 词因此不会被当成 FTS5 的语法关键字。
String ftsQuery(String raw) {
  final terms = <String>[];
  final seen = <String>{};
  for (final token in bigrams(raw)) {
    if (terms.length >= kMaxFtsTerms) break;
    if (!seen.add(token)) continue;
    terms.add(token);
  }
  if (terms.isEmpty) return '';
  return terms.map(_term).join(' AND ');
}

String _term(String token) {
  final escaped = token.replaceAll('"', '""');
  // 单字汉字走前缀查询：索引里只有 bigram，`"深"` 精确匹配命中不了 `深空`。
  final prefix = token.runes.length == 1 && isCjkIdeograph(token.runes.first);
  return prefix ? '"$escaped"*' : '"$escaped"';
}
