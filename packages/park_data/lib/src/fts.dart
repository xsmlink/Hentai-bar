/// `works_fts`（FTS5）的 DDL 与索引文本拼装（`SPEC.md` 9.2 + 16 章「FTS5 中文」）。
///
/// 只用 SQL 自己维护虚表，不用 drift 的 FTS 扩展：9.1 把 `works_fts` 标为
/// `virtual table`，drift 的 `.drift`/FTS 生成器会再引入一层构建期依赖，而这里只需要
/// 一条 `customStatement`。
///
/// 三件事必须一起对齐，否则中文搜不到（16 章）：
/// 1. 虚表用 `tokenize='unicode61'`——它把一整串汉字当**一个** token；
/// 2. 写入前用 `park_media` 的 `bigrams()` 把汉字切成相邻两字，再用空格拼回去；
/// 3. 查询时用 `ftsQuery()` 切同一套词，走短语匹配。
///
/// 外部内容表的 rowid 对应关系由我们自己维护：`works_fts.rowid = works.id`。
library;

import 'package:park_media/park_media.dart';

/// FTS5 虚表名（`SPEC.md` 9.1 / 9.2 冻结）。
const String kWorksFtsTable = 'works_fts';

/// 建表语句。
///
/// 与 9.2 的 DDL 一致，只多一个 `contentless_delete=1`：
/// `content=''` 的 contentless 表**不支持** `DELETE`（SQLite 报
/// `cannot DELETE from contentless fts5 table`），而 `reindexWork` 必须能按 rowid 先删后插。
/// 没有它就只能用「带原始文本的 delete 命令」，一旦标题被改过就会留下脏 token。
/// `contentless_delete=1`（SQLite ≥ 3.43）保留同样「不存原文、只存索引」的语义，
/// 只额外允许按 rowid 删除，MATCH 行为不变。
const String kWorksFtsDdl = '''
CREATE VIRTUAL TABLE IF NOT EXISTS $kWorksFtsTable USING fts5(
  title, author, tags,
  content='', contentless_delete=1, tokenize='unicode61'
)''';

/// 一次 reindex 需要的三列索引文本。
///
/// 每个字段分别切词后用**空格**连接：unicode61 按空白切分，所以连出来的每个 bigram
/// 正好是一个 token。`深空拾荒者` → `深空 空拾 拾荒 荒者`。
class WorksFtsText {
  const WorksFtsText({
    required this.title,
    required this.author,
    required this.tags,
  });

  /// 由作品字段算出三列索引文本。空字段给空串（FTS5 允许空列）。
  factory WorksFtsText.of({
    required String title,
    String? author,
    Iterable<String> tags = const <String>[],
  }) {
    return WorksFtsText(
      title: indexText(title),
      author: indexText(author ?? ''),
      tags: indexText(tags.join(' ')),
    );
  }

  final String title;
  final String author;
  final String tags;

  bool get isEmpty => title.isEmpty && author.isEmpty && tags.isEmpty;
}

/// 把任意文本切成「空格连接的 bigram 串」（写入侧唯一入口）。
///
/// 空串与全标点输入都返回空串——不要返回 `''` 之外的占位符，否则会污染索引。
String indexText(String text) {
  if (text.isEmpty) return '';
  return bigrams(text).join(' ');
}
