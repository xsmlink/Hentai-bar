# P1 进度与待确认清单

> 时间：2026-12-14 ｜ 阶段：**P1 完成** ｜ 下一阶段：P2（search / detail / chapter 全链路 + 三媒体 fixture）
> 判据来源：`docs/spec/SPEC.md` 0.3 节 P1「feed 两页数据正确，游标可用，形状校验生效」
> 接口契约：`docs/contracts/p1-api.md`

---

## 1. 完成情况

| # | 产出 | 位置 | 证据 |
|---|---|---|---|
| 1 | 协议包：manifest 校验、四方法 Schema、错误码 + `retryable`、限额、版本协商 | `packages/park_protocol/` | `dart test` **60 条全绿**，`dart analyze` 0 issue |
| 2 | 运行时包：引擎抽象、实例池（6 / 250 MB / 350 MB / 5 min）、熔断（5 次 / 10 min）、桥白名单 6 API、限速（4 并发 + 150 ms + Retry-After）、`RuntimeHost`、Node 引擎客户端 | `packages/park_runtime/` | `dart test` **76 通过 + 1 跳过**，`dart analyze` 0 issue |
| 3 | 本地假数据服务：三媒体各 4 部作品、两页分页、四条故障注入（403 / 35 s / 坏 JSON / 2.07 MB） | `fixtures/mock-server/` | 见 §2 smoke 表 |
| 4 | 四个真 JS 插件（comic / novel / video / multi） | `fixtures/plugins/` | manifest 4/4 通过协议校验 |
| 5 | Node 引擎壳（NDJSON，沙箱只有 `Source`/`bridge`/`console`/`JSON`） | `harness/engine.js`、`harness/probe.mjs` | `probe` 两页 feed PASS |
| 6 | 工具链：`new` / `lint` / `pack` / `smoke` | `tools/srcli/` | `dart test` **39 条全绿** |
| 7 | 门禁：三条 CI 规则 + 全量测试脚本 + Actions 工作流 | `tools/ci_guard.sh`、`tools/run_all_tests.sh`、`.github/workflows/ci.yml` | 三条规则通过；三包测试 32 s 全绿 |
| 8 | smoke 真后端：串起协议 + 运行时 + 引擎 + mock 源 | `tools/srcli/lib/src/smoke_backend_runtime.dart` | 40 行报告全 pass（见 §2） |

**测试总量**：60 + 76 + 39 = **175 条**单元/契约用例，加 40 行 smoke 与 1 条真引擎集成用例。

## 2. smoke 实跑（P1 判据）

```
$ dart run tools/srcli/bin/srcli.dart smoke
[smoke] mock-server http://127.0.0.1:43759
插件            方法     媒体   状态  耗时ms  说明
com.demo.comic  feed     comic  pass  251     items=2+2 游标=可用 首条=comic-1
com.demo.comic  search   comic  pass  149     items=4
com.demo.comic  detail   comic  pass  152     chapters=3 首章=comic-1-c1
com.demo.comic  chapter  comic  pass  147     pages=3
com.demo.comic  error    -      pass  157     -            # fail=403 → E_BLOCKED
com.demo.comic  error    -      pass  15138   -            # delay=35000 → E_TIMEOUT
com.demo.comic  error    -      pass  113     -            # badjson=1 → E_PARSE
com.demo.comic  error    -      pass  450     -            # oversize=1 → E_LIMIT
com.demo.multi  feed     comic/novel/video  pass …       # 4 方法 × 3 媒体全绿
com.demo.novel  feed/search/detail/chapter  pass …
com.demo.video  feed/search/detail/chapter  pass …
smoke: 40 条全部通过
```

游标断言：第一页 `next` 非空、第二页 `next` 必须为 `null`；媒体断言：`feed` 返回的
`mediaKind` 必须等于请求的媒体，`chapter` 载荷类型必须等于请求的媒体。
`delay=35000` 这类 15 s 级用例只在第一个插件跑，其余标 `skip` 并注明原因（避免重复等待）。

## 3. 待确认清单（文档没写死处采用的默认值）

| # | 位置 | 默认值 | 为什么这么选 | 改起来的成本 |
|---|---|---|---|---|
| Q1 | `feed`/`search` 单页条数 | 500（`kMaxFeedItems`），超出报 `E_LIMIT` | 4.2 只给了 2 MB 返回体上限；500 拦得住「一次返回整库」，又不会误伤正常分页 | 只改一个常量 + 一条用例 |
| Q2 | `retryable` 判定 | `E_NETWORK/E_TIMEOUT/E_BLOCKED` = true，其余 false；插件传来的值一律被宿主覆盖 | 4.4 只给语义不给布尔；UI 只读这个字段 | 改 `errors.dart` 表 + 用例 |
| Q3 | 错误 `message` 长度 | 截到 120 字（字段路径也一起截） | 4.4 要求「人话 ≤120 字」，但形状校验需要长路径 | 若要完整路径，建议另加 `detail` 字段（**需先改文档**） |
| Q4 | `chapters` 顺序 | 要求 `index` 非降序，倒挂报 `E_PARSE` | 4.2 写「按正序」，进度对齐依赖它 | 放宽只需删一条判断 |
| Q5 | 顶层 `auth` 与 `capabilities.auth` | 两处都写时以顶层为准 | 4.1 顶层 `auth` 是安装页数据源 | 记录性约定，无代码风险 |
| Q6 | 429/503 重试次数 | 首次 + 3 次重试，`Retry-After` 等待上限 10 s | 7.2 写「最多 3 次」但没说是否含首次；10 s 上限避免撑爆 30 s 调用预算 | 改 `RetryPolicy` |
| Q7 | 池满 / 触硬线的排队上限 | 60 s，超时报 `E_BLOCKED`（retryable） | 5.2 只写「宁可排队不可崩」，没给上限 | 改 `InstancePool.hardLimitWait` |
| Q8 | WebView 之外的引擎 | CI/桌面用 Node 子进程（`harness/engine.js`），实现同一 `EngineInstance` | 5.1 的 Node 方案就是为桌面准备；Android WebView 池在 P3 接同一接口 | 新增 `WebViewEngineFactory` 即可 |
| Q9 | mock 源地址注入 | 插件读 `bridge.store('baseUrl')`，缺省 `http://127.0.0.1:8787` | 不新增协议字段，用既有 store 通道 | 无 |
| Q10 | 单媒体插件收到 `filter.kind` | 忽略 | `filter` 是源自定义对象，宿主原样透传 | 无 |
| Q11 | `pack` 的索引 url | 占位 `https://example.invalid/plugins/<文件名>`，stderr 提示替换 | 静态托管地址由发布者决定，工具不该猜 | 无 |
| Q12 | 401/403/404 的桥行为 | 401→`E_AUTH`、403→`E_BLOCKED`、其余 4xx 原样给插件判断 | 壳不替插件做业务判断（3.2 纪律） | 改桥的 `_fetch` 映射 |

## 4. 与规格的冲突点与处理

| 冲突 | 处理 |
|---|---|
| 附录 D 的单 `lib/` 目录 vs HANDOFF 5.1 的 monorepo | 按 HANDOFF 建 monorepo；包内目录与附录 D 的四层一一对应（`runtime/` → `park_runtime`，`test/fixtures` → `fixtures/`）。依赖方向 UI → Domain → Runtime → Storage 在包级保持单向：`srcli → runtime → protocol`，protocol 零依赖 |
| 2.3 / 17.2 五条不含项 | 全部未实现；mock 源只用回环地址与自造数据，不采集任何第三方站点 |
| 5.1 「v1.0 只做 Android」 | P1 运行时用 Node 引擎壳跑通协议与桥；Android WebView 池留到 P3（同一 `EngineInstance` 接口） |
| 附录 D 的 `test/fixtures/mock-server` | 放在仓库根 `fixtures/mock-server`（工具链与三个包共用，避免包内相对路径跨包引用） |
| 7.2「连续 3 次失败切下一个域」 | P1 未实现（属数据层的「当前域偏好」），已在 runtime README 登记，P2 在桥外加一层即可 |
| Flutter SDK（1.3 GB）未安装 | `apps/park_app/` 目前只有占位说明；P3 前按 `bootstrap.sh` 装 Flutter，P1/P2 不需要 |

## 5. 复现命令

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn

# 单包
(cd packages/park_protocol && dart pub get && dart analyze && dart test)   # 60
(cd packages/park_runtime  && dart pub get && dart analyze && dart test)   # 76 + 1 skip
(cd tools/srcli            && dart pub get && dart analyze && dart test)   # 39

# 全量 + 门禁
bash tools/run_all_tests.sh
bash tools/ci_guard.sh

# P1 判据
dart run tools/srcli/bin/srcli.dart smoke                 # 40 行，退出码 0
PARK_ENGINE=1 dart test packages/park_runtime/test/node_engine_integration_test.dart
node harness/probe.mjs fixtures/plugins/com.demo.comic    # 两页 feed + 游标
```

## 6. 下一步（P2）

1. 接 `search / detail / chapter` 的**错误码矩阵**：每媒体 × 每错误码逐条断言（P1 已覆盖 4 条通用错误路径）。
2. 补 7.2 的域名切换（3 次失败切下一个 `hosts`）与「当前域」偏好存储。
3. 漫画 / 小说 / 视频三条媒体管线的纯函数部分（bigram、裁白边、分页排版、CBZ 命名）先落 `packages/park_media`，为 P3 的 UI 铺路。
