# park_runtime — 源插件运行时（P1）

`SPEC.md` 第 3/5/6/7 章与 `docs/contracts/p1-api.md` §2/§3/§5.2 的 Dart 实现。**它不认识任何站点**，
也不做媒体类型语义判断：只负责加载引擎、桥接网络与存储、限速重试、熔断、超时和结果形状校验。

- 依赖：`park_protocol`（path）+ Dart SDK；HTTP 只用 `dart:io` 的 `HttpClient`，无第三方运行时依赖。
- 时间：所有与时间相关的判断（空闲回收、熔断窗口、限速间隔、请求/调用超时）都走可注入 `Clock`，
  单测用 `FakeClock` 快进，不读系统墙钟。

## 目录

| 文件 | 职责 |
|---|---|
| `lib/park_runtime.dart` | 唯一公开入口（barrel） |
| `lib/src/engine.dart` | `EngineInstance` / `EngineFactory` / `SourcePackage` |
| `lib/src/registry.dart` | `SourceRegistry` + `MemorySourceRegistry`（`get(id)`） |
| `lib/src/pool.dart` | `InstancePool`：≤6、懒启动、LRU、空闲 5 min、软 250 MB / 硬 350 MB |
| `lib/src/breaker.dart` | `Breaker`：10 min 窗口 5 次失败 → 打开 10 min，`state(id)` 给源管理页 |
| `lib/src/bridge.dart` | `SourceBridge`：六个白名单 API 的宿主实现 |
| `lib/src/rate_limiter.dart` | `RateLimiter` + `Retry-After` 解析 + 退避常量 |
| `lib/src/http.dart` | `HttpTransport` 抽象 + `IoHttpTransport` |
| `lib/src/store.dart` | 每源 KV（1 MB）与落盘接口 |
| `lib/src/cookie_jar.dart` | 每源 Cookie 罐（内存实现 + 落盘接口） |
| `lib/src/log_buffer.dart` | 源日志环形缓冲（200 条，可导出） |
| `lib/src/crypto.dart` | 纯 Dart `md5/sha1/sha256/sha512` + HMAC（不引第三方依赖） |
| `lib/src/host_rotation.dart` | `HostRotator` / `HostPreference`：`SPEC.md` 7.2 域名切换与「当前域」偏好 |
| `lib/src/host.dart` | `RuntimeHost.invoke`：照 `SPEC.md` 5.4 的六步 |
| `lib/src/node_engine.dart` | `NodeEngineFactory` / `NodeEngineClient`（NDJSON，契约 §3） |
| `lib/src/assembly.dart` | `ParkRuntime.standard(...)`：装配并保证池的销毁钩子接到 `bridge.flush` |
| `lib/src/timeouts.dart` | `raceTimeout`：与注入时钟配合的超时竞速 |

## 域名切换（`SPEC.md` 7.2）

规格原文：「连续 3 次失败 → 按 manifest `hosts` 顺序尝试下一个，成功后写本地偏好的『当前域』，
不改插件文件」。本包把它拆成两个宿主侧对象（**都不进插件可见的世界**）：

- `HostPreference`：每源「当前域」。只属于宿主——`SourceStore` 是插件 KV 命名空间
  （`SPEC.md` 5.3），插件能读写它，所以当前域**不写在那里**；插件既看不到也不需要知道。
  落盘走可选的 `HostPreferencePersistence`（宿主存储层实现），默认 `MemoryHostPreference`
  只存内存：进程重启回到 `hosts.first`。这是安全的退化，正确性由 `hosts` 白名单保证。
- `HostRotator`：按 `hosts` **顺序**维护下一个候选，并记连续失败计数。

计数口径：

| 情况 | 行为 |
|---|---|
| `E_NETWORK` / `E_TIMEOUT` | 计入；同一 host 连续 3 次 → 切到 `hosts` 的下一个，该 host 计数清零 |
| `E_BLOCKED` / `E_AUTH` / `E_HOST` / `E_PARSE` / `E_LIMIT` | **不计数**：403 是源拒绝、401 是没登录、`E_HOST` 是插件写错域名、`E_PARSE`/`E_LIMIT` 是数据问题，换域一个也解决不了 |
| 任意一次成功（拿到可用响应） | 该源计数全部清零（含「已走完全表」标记）。429/503/5xx **不算**：它们还要重试，最终仍失败时报的是 `E_NETWORK`，得让它能累计 |
| 5xx 重试仍失败（报 `E_NETWORK`） | 对该域记一次失败；但换域只**下次 fetch 生效**（本次的「最多重写一次」额度留给了传输失败） |
| `hosts` 全表轮完仍失败 | 停在该域，**不绕回第一域**（每轮最多走完列表一遍），只记一条日志 |

桥里的接入点（`SourceBridge._fetch`）：

1. **先按插件给的 URL 做白名单校验**（端口不参与），校验失败照旧 `E_HOST`——这一步不因切换放宽。
2. 该源有**有效**当前域（存在且在 `hosts` 内）且不等于 URL 的 host 时，把 URL 的 host 换成它：
   **只换 host，scheme / 端口 / 路径 / query / fragment 原样保留**
   （`https://api.a:8443/v1/feed?page=2` → `https://api.b:8443/v1/feed?page=2`）。
   没有有效偏好时**不动原 URL**，P1 行为逐字节不变。
3. 传输类失败 → `recordFailure`；达到阈值且 `hosts` 里还有下一个域 → **同一次 `fetch` 内重写一次域并重试一次**。
   只重写一次：第二次仍失败就按原错误码抛出，不把 30 s 调用预算耗在轮转上。
4. 拿到响应 → `recordSuccess` + 落盘当前域（`flushPending` 在每次 fetch 与 `bridge.flush` 里等）。

域名字来自 manifest `hosts`（`ManifestParser` 已校验为裸主机名），所以重写只可能在白名单内发生；
偏好指向已从 manifest 移除的域时 `preferredHostFor` 返回 `null`，请求走原 URL / `hosts.first`。

## 用法

```dart
import 'package:park_runtime/park_runtime.dart';

final runtime = ParkRuntime.standard(
  factory: NodeEngineFactory(bridge: ...), // 或任何 EngineFactory
  registry: MemorySourceRegistry()..put(pkg),
  transport: IoHttpTransport(),
  storePersistence: ...,
  cookiePersistence: ...,
  hostPreferencePersistence: ...,   // 可选：7.2 的「当前域」偏好落盘（默认只存内存）
  authLauncher: (pkg, url) async => true,
);

final page = await runtime.host.invoke(pkg.sourceId, 'feed', {'page': 1});
page.feed;                       // FeedPage
runtime.breaker.state(pkg.sourceId); // 源管理页标红用
await runtime.shutdown();
```

## 关键语义

- **`RuntimeHost.invoke` 顺序**：`E_NOTFOUND` → `E_BLOCKED` → `E_UNSUPPORTED` → `E_LIMIT`(入参 64 KB)
  → 执行（30 s 超时即回收实例 + `E_TIMEOUT`）→ `E_LIMIT`(返回体 2 MB) → `Schema.validate`（`E_PARSE` 原样抛）
  → 成功清零熔断。引擎 `{ok:false,error}` 走 `ParkError.fromJson`。
- **池**：同源并发调用等同一个创建 future（不并发创建）；容量满时先 LRU 回收**空闲**实例，全忙则排队；
  每一条销毁路径都先跑 `PoolEvictionHook`（`ParkRuntime.standard` 已接成 `bridge.flush`）。
- **桥**：`hosts` 白名单按**域名**校验，端口不参与；白名单外的 API 一律 `E_UNSUPPORTED`。
- **`fetch`**：只放行 http/https；单请求 15 s 超时（插件 `timeoutMs` 只能调小）；
  429/503 读 `Retry-After`（秒或 HTTP 日期）最多 3 次，无头则 1s→3s→9s；5xx 重试 1 次后 `E_NETWORK`；
  401 → `E_AUTH`、403 → `E_BLOCKED`、404 等其它 4xx **原样返回**给插件判断。
- **`store`**：按 UTF-8 JSON 字节计容量，超 1 MB → `E_LIMIT`，且不落半截。
- **`crypto`**：`md5|sha1|sha256|sha512` 与对应 HMAC，返回小写 hex；未知算法 → `E_INTERNAL`。

## 测试

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
dart analyze
dart test                        # 池 / 熔断 / 桥 / 限速 / 域名切换 / invoke / NDJSON 线协议
PARK_ENGINE=1 dart test          # 另外启用 harness/engine.js 的集成用例（依赖 fixtures-dev）
```

- 假引擎（`test/support/fakes.dart`）覆盖 `RuntimeHost` 语义，**不依赖** `harness/engine.js`。
- `test/node_engine_test.dart` 自带桩引擎脚本，跑真 `node` 验证 NDJSON 三向收发；没有 node 时自动跳过。
- 真引擎集成用例（`test/node_engine_integration_test.dart`）默认跳过，`PARK_ENGINE=1` 时启用。

## 待确认清单（文档没写死、本包取的默认值）

| 位置 | 默认值 | 理由 | 改动影响 |
|---|---|---|---|
| `RateLimiter` 的 `Retry-After` 上限 | 10 s（`kMaxRetryAfterWait`） | `SPEC.md` 只要求「尊重 `Retry-After`」；单请求 15 s、整体调用 30 s，按服务器说的等一小时必然超时 | 只影响单次 fetch 的等待上限，调大即可 |
| 硬线排队上限 | 60 s 后 `E_BLOCKED` 并记日志 | 5.2 要求「宁可排队不可崩」，但排队必须有终点；`E_BLOCKED.retryable=true`，UI 可重试 | 调大 = 更能等，调小 = 更快失败 |
| 池满（6 个全忙）排队上限 | 60 s 后 `E_BLOCKED` | 同上 | 同上 |
| 401 / 403 / 404 的桥行为 | 401→`E_AUTH`、403→`E_BLOCKED`、其余 4xx 原样返回 | 契约 §2.1 只列了四个失败码；4xx 语义应由插件判断（如「作品不存在」） | 若某源需要在桥层拦截 404，改成抛 `E_NOTFOUND` |
| `store` 键的形态 | 任意非空字符串，键与值一起计容量 | 6/5.3 只说「每源 1 MB」，没规定键格式 | 无 |
| 内存探针 | 默认 `ZeroMemoryProbe`（认为内存充裕） | 平台 API 未接；之所以做成 `MemoryProbe` 就是为了后续替换 | 接上后软/硬线才真正生效 |
| 定时清扫间隔 | 30 s（`sweepInterval`） | 5.2 只写「空闲 5 min 回收」，清扫频率是实现细节 | 越小越及时，越大越省电 |
| `SPEC.md` 7.2「域名切换」阈值与口径 | 连续 **3** 次**传输类**失败（`E_NETWORK`/`E_TIMEOUT`）切下一个；一次 fetch 最多换域一次；全表轮完停住 | 7.2 只写「连续 3 次失败」没写哪类失败、也没写「换完要不要绕回」。只认传输类 = 不把 403/401 这种「换域也没用」的错误算进去；只换一次 = 不烧穿 30 s 调用预算；不绕回 = 避免源整体挂掉时无限轮转 | 改 `kHostFailureThreshold` / `kHostFailureCodes` / `fetch` 里的 `hostRewrites` 上限 |
| 「当前域」的存放位置 | 宿主侧 `HostPreference`（可选落盘），**不写插件 `SourceStore`** | 5.3 的 store 是插件 KV 命名空间，插件能读写；当前域是宿主容灾状态，插件不该依赖，也不该能改 | 接存储层时实现 `HostPreferencePersistence`（如 drift 一张 `source_host_pref`） |
| 偏好失效（manifest 换过域名） | 静默回退原 URL / `hosts.first`，不报错 | 7.2 没写；回退不会把请求发到白名单外（`hosts` 校验照旧） | 无需改；日志里有 `using current host` 可查 |
| 卸载源时是否清当前域 | 桥的 `detach` **不**主动清；调用方可用 `bridge.hostRotator.preference.clear(id)`（清内存 + 落一个空串，新实例不会读回旧域） | 5.3 只点名「Cookie、store、缓存与统计」；偏好残留无副作用（白名单兜底），主动清由卸载流程决定 | 若要求「卸载即清」，在卸载流程里补一行 |

## 与规格/契约的关系

- 错误码、限额、方法名、返回形状全部来自 `park_protocol`，本包**不重复定义**、不新增码。
- `RuntimeHost` 的构造参数按契约 §5.2：`factory / registry / bridge / pool / breaker / invokeTimeout`，
  额外允许注入 `clock` 与 `log`（测试与诊断用），不影响签名含义。
- 契约里写 `required Pool pool`，本包类名是 `InstancePool`，并保留 `typedef Pool = InstancePool`。
