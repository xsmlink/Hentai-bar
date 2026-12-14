/// 故障注入（SPEC 14.1 / 契约第 4 节）：
/// `?fail=403`、`?delay=35000`、`?badjson=1`、`?oversize=1`，可任意组合，任一接口都生效。
library;

/// 单次请求的故障配置。
class Faults {
  const Faults({
    this.fail,
    this.delayMs = 0,
    this.badjson = false,
    this.oversize = false,
  });

  /// 非空即直接返回该状态码（默认 403），并带 `Retry-After: 1`。
  final int? fail;

  /// 响应前先等这么久（毫秒），用于触发宿主的 30 s 超时 → E_TIMEOUT。
  final int delayMs;

  /// 200 但 body 是非法 JSON 文本 `{"items":`，用于触发 E_PARSE。
  final bool badjson;

  /// 200 且 body 是 2 MB 以上的**合法** JSON，用于触发 E_LIMIT。
  final bool oversize;

  bool get any => fail != null || delayMs > 0 || badjson || oversize;

  static Faults parse(Map<String, String> query) {
    final rawFail = query['fail'];
    final rawDelay = query['delay'];
    var delay = int.tryParse(rawDelay ?? '') ?? 0;
    if (delay < 0) delay = 0;
    if (delay > _kMaxDelayMs) delay = _kMaxDelayMs;
    return Faults(
      fail: rawFail == null ? null : (int.tryParse(rawFail) ?? 403),
      delayMs: delay,
      badjson: _truthy(query['badjson']),
      oversize: _truthy(query['oversize']),
    );
  }

  static bool _truthy(String? value) {
    if (value == null) return false;
    final v = value.trim().toLowerCase();
    return v.isNotEmpty && v != '0' && v != 'false' && v != 'no';
  }

  static const int _kMaxDelayMs = 120000;
}

/// badjson 注入的 body：108 字节都不到的非法 JSON（契约里写死的 `{"items":`）。
const String kBadJsonBody = '{"items":';

/// 超限注入的 body：合法的 `{"items":[...]}`，体积 > 2 MB（宿主 kMaxResultBytes 的 2 倍余量）。
String oversizeBody() {
  final cached = _oversizeCache;
  if (cached != null) return cached;
  final filler = 'o' * 480;
  final items = <String>[];
  var total = 0;
  var i = 0;
  while (total <= _kMinOversizeBytes) {
    i += 1;
    final item = '{"id":"bulk-$i","title":"oversize item $i","mediaKind":"comic",'
        '"tags":["oversize"],"summary":"$filler"}';
    items.add(item);
    total += item.length;
  }
  final body = '{"items":[${items.join(',')}]}';
  _oversizeCache = body;
  return body;
}

const int _kMinOversizeBytes = 2 * 1024 * 1024 + 65536;
String? _oversizeCache;

/// `?oversize=1` 按接口返回**该接口自己的形状**，否则 `detail`/`chapter` 的插件会先因为
/// 形状不对报 `E_PARSE`，而不是宿主体积上限的 `E_LIMIT`。
String oversizeBodyFor(String path) {
  if (path.startsWith('/v1/detail')) return _detailOversizeBody();
  if (path.startsWith('/v1/chapter')) return _chapterOversizeBody();
  return oversizeBody();
}

String _detailOversizeBody() {
  final cached = _detailOversizeCache;
  if (cached != null) return cached;
  final title = List<String>.filled(10, '章节标题').join();
  final chapter = '{"id":"oversize-c","title":"$title","index":1,"count":1}';
  final items = <String>[];
  var total = 0;
  var i = 0;
  while (total <= _kMinOversizeBytes && i < 5000) {
    i += 1;
    items.add(chapter.replaceFirst('"oversize-c"', '"oversize-c$i"'));
    total += chapter.length;
  }
  final body = '{"work":{"id":"oversize","title":"oversize work","tags":[],'
      '"mediaKind":"comic"},"chapters":[${items.join(',')}]}';
  _detailOversizeCache = body;
  return body;
}

String _chapterOversizeBody() {
  final cached = _chapterOversizeCache;
  if (cached != null) return cached;
  final page = '{"url":"http://127.0.0.1/p.png","width":800,"height":1200}';
  final pages = <String>[];
  var total = 0;
  while (total <= _kMinOversizeBytes) {
    pages.add(page);
    total += page.length;
  }
  final body = '{"kind":"comic","pages":[${pages.join(',')}]}';
  _chapterOversizeCache = body;
  return body;
}

String? _detailOversizeCache;
String? _chapterOversizeCache;
