# P1 接口契约（并行开发的唯一对齐点）

> 状态：**冻结**（2026-12-14，P1 开工）。改动须同步本文件与 `SPEC.md`，并抬 `minHostVersion`。
> 范围：`park_protocol`（协议模型与校验）、`park_runtime`（引擎/池/桥/限速）、`harness`（Node 引擎壳）、
> `fixtures/mock-server`（本地假数据服务）、`fixtures/plugins`（四个真 JS 插件）。
> 本文件只写**跨目录的接口**；单个目录内部实现自由。

---

## 1. 目录与写范围

| 目录 | 归属 | 说明 |
|---|---|---|
| `packages/park_protocol` | Lead | 协议模型、manifest 校验、四方法 Schema 校验、错误码与 `retryable`、限额 |
| `packages/park_runtime` | runtime-dev | 引擎抽象、实例池、熔断、桥（白名单 6 方法）、限速/重试、RuntimeHost |
| `fixtures/mock-server` | fixtures-dev | 三媒体假数据 + 故障注入（403 / 慢 / 坏 JSON / 超限） |
| `fixtures/plugins/{com.demo.comic,com.demo.novel,com.demo.video,com.demo.multi}` | fixtures-dev | 真 JS 插件，`source.json` + `main.js` |
| `harness/` | fixtures-dev | Node 引擎壳：加载 `main.js`，按第 4 节与宿主交换 JSON |
| `tools/srcli` | tooling-dev | `new` / `lint` / `pack` / `smoke` |
| `.github/workflows/ci.yml` | tooling-dev | 三条 CI 规则 + 全量测试 |

`packages/*/pubspec.yaml`、根 `analysis_options.yaml`、根 `docs/` 由 Lead 写；其他人不碰。

---

## 2. 插件 JS 契约（`main.js`）

```js
Source.register({
  async feed({ page, filter })        { return { items: [Work], next: '2' }; },
  async search({ query, page, filter }){ return { items: [Work], next: null }; },
  async detail({ id })                { return { work: Work, chapters: [Chapter] }; },
  async chapter({ id })               { return { kind: 'comic' | 'novel' | 'video', ... }; }
});
```

- 入参、返回体**一律纯 JSON**：禁止函数、`Date`、`undefined` 作字段值、二进制。
- 插件只允许看到四个全局：`Source`、`bridge`、`console`、`JSON`。`fetch` / `XMLHttpRequest` /
  `require` / `process` / `eval` / `new Function` 必须不存在（`srcli lint` 与 CI 都会查）。
- 抛错：`throw new Error(msg)` 后由引擎补 `E_INTERNAL`；`throw { code: 'E_AUTH', message }`
  即视为协议错误（只认冻结表里的码，`srcli lint` 校验）。
- 版本：`apiVersion` 固定 `1`。

### 2.1 `bridge`（宿主侧实现，插件侧只有这些）

| 调用 | 返回 | 失败 |
|---|---|---|
| `await bridge.fetch({url, method?, headers?, body?, timeoutMs?})` | `{status, headers, text}` | `E_HOST` / `E_NETWORK` / `E_TIMEOUT` / `E_BLOCKED` |
| `await bridge.store.get(key)` / `.set(key, value)` / `.remove(key)` | 值 / `true` / `true` | `E_LIMIT`（>1 MB） |
| `await bridge.crypto.digest(algo, text)` / `.hmac(algo, key, text)` | hex 字符串 | `E_INTERNAL` |
| `await bridge.log.write(level, msg)` | `null` | — |
| `await bridge.auth.openLogin(url)` / `.status()` | `bool` / `{loggedIn}` | `E_UNSUPPORTED` |
| `await bridge.now()` | 毫秒时间戳 | — |

`bridge.fetch` 由**宿主**执行：只放行 `source.json` 的 `hosts`，同域并发 ≤ 4、最小间隔 150 ms、
单请求超时 15 s、5xx 重试 1 次、429/503 读 `Retry-After`。插件不得自带 UA 伪装。

---

## 3. 引擎传输协议（NDJSON，一行一 JSON）

Node 引擎壳（`harness/engine.js`）与宿主进程通过 stdin/stdout 交换，宿主 ↔ 引擎各一进程：

**宿主 → 引擎**

```json
{"t":"load","dir":"/abs/path/to/plugin"}
{"t":"invoke","rid":"1","method":"feed","params":{"page":1},"timeoutMs":30000}
{"t":"bridgeResult","rid":"b1","ok":true,"result":{}}
{"t":"bridgeResult","rid":"b1","ok":false,"error":{"code":"E_HOST","message":"..."}}
{"t":"dispose"}
```

**引擎 → 宿主**

```json
{"t":"loaded","ok":true}
{"t":"result","rid":"1","ok":true,"data":{}}
{"t":"result","rid":"1","ok":false,"error":{"code":"E_PARSE","message":"..."}}
{"t":"bridge","rid":"b1","api":"fetch","args":{"url":"..."}}
```

规则：

1. 一个引擎实例**同时只跑一个 invoke**，其余排队（单个 WebView/进程即串行）。
2. 宿主可为同一 `rid` 发多条 `bridge` 请求；桥调用计入该次 invoke 的 30 s 预算。
3. 引擎收到未知 `t` 时忽略；宿主 30 s 未收到 `result` 即杀进程并报 `E_TIMEOUT`。
4. `error.code` 必须是冻结表里的字符串；引擎不得自造。

---

## 4. mock-server 契约

`dart run fixtures/mock-server/bin/server.dart --port 8787`（`--port 0` 取随机端口并打印实际值）。
数据三套：`comic` / `novel` / `video`，每套 ≥ 3 部作品 × ≥ 2 章。

| 路径 | 返回 |
|---|---|
| `GET /v1/feed?kind=comic&page=1&size=10` | `{items:[Work], next:"2"\|null}` |
| `GET /v1/search?kind=comic&q=...&page=1` | 同上（`q` 空则返回全部） |
| `GET /v1/detail?id=comic-1` | `{work, chapters}`（章节正序，`index` 从 1） |
| `GET /v1/chapter?id=comic-1-c1` | comic/novel/video 三种载荷 |
| `GET /img/{comic-1}/{1..n}.png` | 1×1 PNG（magic 正确即可） |
| `GET /media/{video-1}/master.m3u8` | 静态 m3u8 文本 |

故障注入（任一接口都支持，可组合）：

| 参数 | 行为 |
|---|---|
| `?fail=403` | 403 + `Retry-After: 1` |
| `?delay=35000` | 35 s 后才响应 |
| `?badjson=1` | 返回字符串 `{"items":`（非法 JSON，但 200） |
| `?oversize=1` | 返回 2 MB+ 的合法 JSON（触发 `E_LIMIT`） |

### 4.1 插件取 baseUrl 的方式（不改协议）

插件内固定写法：

```js
const base = (await bridge.store.get('baseUrl')) || 'http://127.0.0.1:8787';
```

宿主在跑 smoke 前把实际地址写进该源的 store（`store.set('baseUrl', 'http://127.0.0.1:PORT')`），
生产环境不写就走 `source.json` 里声明的默认地址。

---

## 5. Dart 公共 API（跨包）

### 5.1 `park_protocol`

```dart
import 'package:park_protocol/park_protocol.dart';

// 常量
const kApiVersion = 1;
const kMethodFeed = 'feed', kMethodSearch = 'search', kMethodDetail = 'detail', kMethodChapter = 'chapter';
const kMaxParamsBytes   = 64 * 1024;
const kMaxResultBytes   = 2 * 1024 * 1024;
const kMaxChapters      = 5000;
const kMaxNovelContentBytes = 512 * 1024;

enum MediaKind { comic, novel, video }
enum ErrorCode { network, timeout, blocked, auth, notfound, parse, limit, host, unsupported, internal } // code 见 .wire

class ParkError implements Exception {
  final ErrorCode code; final String? sourceKey; final String? method;
  final String message; final bool retryable;
  bool get isFatal;
  Map<String, Object?> toJson();
  static ParkError fromJson(Object? json, {String? sourceKey, String? method});
}

class Manifest { /* 解析 + 校验：id/name/version/apiVersion/mediaKind/entry/hosts/capabilities/... */ }
class ManifestParser { static Manifest parse(Object? json, {ManifestOptions options}); }

class Work { String id, title; String? cover, author, summary, latest; List<String> tags; MediaKind mediaKind; Map<String,Object?>? extra; Map<String,Object?> raw; }
class Chapter { String id, title; int index; String? group; int? count; }
class FeedPage { List<Work> items; String? next; }
class DetailResult { Work work; List<Chapter> chapters; }

sealed class ChapterPayload {}          // 三种媒体载荷
class ComicPayload  extends ChapterPayload { List<ComicPage> pages; }
class NovelPayload  extends ChapterPayload { String format; String content; String? title; }
class VideoPayload  extends ChapterPayload { List<VideoStream> streams; int? durationSec; String? poster; }

class Schema {
  /// 形状校验入口：失败抛 ParkError(E_PARSE)，message 形如
  /// `feed.items[2].title: expected string ≤200, got int(300)`
  static Validated validate(String method, {required Set<MediaKind> declaredKinds, required Object? data});
}

sealed class Validated { FeedPage? get feed; DetailResult? get detail; ChapterPayload? get chapter; }
```

### 5.2 `park_runtime`

```dart
import 'package:park_runtime/park_runtime.dart';

abstract class EngineInstance { Future<String> invoke(String method, Map<String,Object?> params); Future<void> dispose(); }
abstract class EngineFactory  { Future<EngineInstance> create(SourcePackage pkg); }

class SourcePackage { String dir, sourceId; Manifest manifest; }   // load 前已校验

class RuntimeHost {
  RuntimeHost({required EngineFactory factory, required SourceRegistry registry,
               required SourceBridge bridge, required Pool pool, required Breaker breaker,
               Duration invokeTimeout = const Duration(seconds: 30)});
  Future<Validated> invoke(String sourceId, String method, Map<String,Object?> params);
  Future<void> shutdown();
}

class InstancePool { /* ≤6 实例、LRU、空闲 5 min 回收、软 250MB 提前回收空闲、硬 350MB 阻塞新开 */ }
class Breaker      { /* 10 min 窗口内 5 次失败 → 开 10 min */ }
class SourceBridge { /* 6 个白名单方法的宿主实现 + hosts 校验 + 限速 */ }
class RateLimiter  { /* 同域并发 4 / 最小间隔 150ms / Retry-After / 5xx 重试 1 次 */ }
class MemoryProbe  { Future<int> currentBytes(); }   // 可注入，测试用假值
```

`RuntimeHost.invoke` 的语义（照 `SPEC.md` 5.4）：

1. registry 无此源 → `E_NOTFOUND`；
2. breaker 打开 → `E_BLOCKED`；
3. pool 取实例（懒启动、LRU）→ 执行 → **30 s** 超时即回收实例并抛 `E_TIMEOUT`；
4. 入参 ≤ 64 KB、返回体 ≤ 2 MB，超限 `E_LIMIT`；
5. `Schema.validate` 失败 → `E_PARSE`（不重试、不截断）；
6. 成功清零窗口失败计数。

---

## 6. 验收（P1 判据）

- `cd packages/park_protocol && dart test` 全绿（含形状用例与错误码穷举）。
- `cd packages/park_runtime && dart test` 全绿（池/熔断/白名单限速/超时/限额）。
- `dart run tools/srcli/bin/srcli.dart smoke fixtures/plugins/com.demo.comic` → feed 第一页与第二页
  都通过，`next` 可用，形状校验生效（故意做坏的 fixture 报 `E_PARSE`）。
- 三条 CI 规则 grep 干净。
