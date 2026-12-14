/// 报告层：`level file:line message` 的统一格式与退出码约定。
library;

/// 严重级别。`error` 让 `lint` 以退出码 1 结束，`warning` 不会。
enum Severity {
  error,
  warning,
  info;

  String get wire => name;
}

/// 一条检查结果。
class Issue {
  const Issue(this.level, this.file, this.line, this.message);

  const Issue.error(this.file, this.line, this.message)
      : level = Severity.error;

  const Issue.warning(this.file, this.line, this.message)
      : level = Severity.warning;

  const Issue.info(this.file, this.line, this.message) : level = Severity.info;

  final Severity level;
  final String file;
  final int line;
  final String message;

  bool get isError => level == Severity.error;

  /// `level file:line message`（SPEC 14 规定的可 grep 格式）。
  String format() => '${level.wire} $file:$line $message';

  @override
  String toString() => format();
}

/// 汇总一组结果：有 error 即失败。
class Report {
  Report(this.issues);

  Report.empty() : issues = <Issue>[];

  final List<Issue> issues;

  int get errorCount => issues.where((Issue i) => i.isError).length;

  int get warningCount =>
      issues.where((Issue i) => i.level == Severity.warning).length;

  bool get hasError => errorCount > 0;

  /// 有 error → 1，否则 0。
  int get exitCode => hasError ? 1 : 0;

  void add(Issue issue) => issues.add(issue);

  void addAll(Iterable<Issue> more) => issues.addAll(more);

  /// 排序输出：error 在前，再按文件与行号。
  List<Issue> sorted() {
    final List<Issue> out = List<Issue>.of(issues);
    out.sort((Issue a, Issue b) {
      final int byLevel = b.level.index.compareTo(a.level.index);
      if (byLevel != 0) return byLevel;
      final int byFile = a.file.compareTo(b.file);
      if (byFile != 0) return byFile;
      return a.line.compareTo(b.line);
    });
    return out;
  }
}

/// 退出码（四个命令共用，见 `docs/contracts/p1-api.md` 与 SPEC 14）。
abstract final class SrExitCode {
  /// 成功。
  static const int ok = 0;

  /// 校验失败（lint 有 error、pack 失败、smoke 断言失败）。
  static const int failed = 1;

  /// smoke 依赖未就绪（`park_runtime` / `harness/engine.js` / mock-server 缺失）。
  static const int depsMissing = 2;

  /// smoke 断言尚未接入（骨架阶段：命令行、报告表格、退出码已就绪）。
  static const int notWired = 3;

  /// 用法错误（参数缺失、未知命令）。
  static const int usage = 64;
}
