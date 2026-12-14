/// 每源 Cookie 罐（`SPEC.md` 5.3 / 6：`bridge.fetch` 自动带该源的罐）。
///
/// P1 只做内存实现；生产要接持久化目录 `cookies/<sourceId>/`。接口保持不变，
/// 上层（桥、池的落盘钩子）因此不感知实现。
library;

/// Cookie 罐抽象。
abstract interface class CookieJar {
  /// 拼给 `Cookie` 请求头的值；该域没有 cookie 时返回 `null`。
  Future<String?> headerFor(Uri uri);

  /// 吸收响应里的 `Set-Cookie`。
  Future<void> accept(Uri uri, List<String> setCookie);

  /// 落盘（实例销毁前由池的钩子调用）。
  Future<void> persist();

  /// 当前内容快照（测试/诊断用）。
  Map<String, String> snapshot();
}

/// 罐的落盘后端。
abstract interface class CookiePersistence {
  Future<Map<String, String>?> load(String sourceId);

  Future<void> save(String sourceId, Map<String, String> cookies);
}

/// 内存落盘。
class MemoryCookiePersistence implements CookiePersistence {
  final Map<String, Map<String, String>> _saved = <String, Map<String, String>>{};

  @override
  Future<Map<String, String>?> load(String sourceId) async {
    final Map<String, String>? saved = _saved[sourceId];
    return saved == null ? null : Map<String, String>.of(saved);
  }

  @override
  Future<void> save(String sourceId, Map<String, String> cookies) async {
    _saved[sourceId] = Map<String, String>.of(cookies);
  }

  /// 已落盘的源 id（测试用）。
  Iterable<String> get savedSources => _saved.keys;
}

/// 内存 Cookie 罐：按 `host\\x00name` 存，域隔离最简单可靠。
class MemoryCookieJar implements CookieJar {
  MemoryCookieJar({
    required this.sourceId,
    CookiePersistence? persistence,
    Map<String, String>? initial,
  })  : _persistence = persistence,
        _cookies = <String, String>{...?initial};

  final String sourceId;
  final CookiePersistence? _persistence;
  final Map<String, String> _cookies;

  /// 便于测试注入的钩子：每次 [persist] 前被调用。
  void Function(Map<String, String> cookies)? onPersist;

  @override
  Future<String?> headerFor(Uri uri) async {
    final String host = uri.host.toLowerCase();
    final List<String> parts = <String>[];
    _cookies.forEach((String key, String value) {
      final int sep = key.indexOf('\u0000');
      if (sep < 0) return;
      if (key.substring(0, sep) != host) return;
      parts.add('${key.substring(sep + 1)}=$value');
    });
    if (parts.isEmpty) return null;
    return parts.join('; ');
  }

  @override
  Future<void> accept(Uri uri, List<String> setCookie) async {
    final String host = uri.host.toLowerCase();
    for (final String raw in setCookie) {
      final String firstPair = raw.split(';').first.trim();
      final int eq = firstPair.indexOf('=');
      if (eq <= 0) continue;
      final String name = firstPair.substring(0, eq).trim();
      final String value = firstPair.substring(eq + 1).trim();
      if (name.isEmpty) continue;
      _cookies['$host\u0000$name'] = value;
    }
  }

  @override
  Future<void> persist() async {
    onPersist?.call(snapshot());
    final CookiePersistence? persistence = _persistence;
    if (persistence != null) {
      await persistence.save(sourceId, snapshot());
    }
  }

  @override
  Map<String, String> snapshot() => Map<String, String>.of(_cookies);

  /// 从落盘数据恢复（同步；`host\x00name` 形式的键）。
  void restore(Map<String, String> cookies) {
    _cookies
      ..clear()
      ..addAll(cookies);
  }
}
