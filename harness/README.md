# harness/

P1 的**桌面 / CI 引擎壳**：把插件 `main.js` 跑在 Node 的 `vm` 上下文里，用一行一 JSON（NDJSON）
的传输协议跟宿主进程交换 `load` / `invoke` / `bridge` / `bridgeResult`。

Android 上这一层会换成 **WebView 隐藏实例池**（SPEC 5.1），但**传输协议与插件契约完全相同**——
所以这里跑通的东西，换到池里只需要换 `EngineFactory` 的实现，插件一行都不用改。

零 npm 依赖：只用 `node:fs` / `node:path` / `node:vm` / `node:crypto` / `node:readline`。

## 文件

| 文件 | 作用 |
|---|---|
| `engine.js` | 引擎壳：加载插件、沙箱、串行 invoke 队列、桥调用转发、错误映射 |
| `probe.mjs` | 自检脚本：起 mock-server + 起引擎 + load 插件 + 调两次 `feed`，打印 items 与 next |

## 传输协议（契约第 3 节）

宿主 → 引擎：

```json
{"t":"load","dir":"/abs/path/to/plugin"}
{"t":"invoke","rid":"1","method":"feed","params":{"page":1},"timeoutMs":30000}
{"t":"bridgeResult","rid":"b1","ok":true,"result":{}}
{"t":"bridgeResult","rid":"b1","ok":false,"error":{"code":"E_HOST","message":"..."}}
{"t":"dispose"}
```

引擎 → 宿主：

```json
{"t":"loaded","ok":true}
{"t":"loaded","ok":false,"error":{"code":"E_PARSE","message":"main.js did not call Source.register"}}
{"t":"result","rid":"1","ok":true,"data":{}}
{"t":"result","rid":"1","ok":false,"error":{"code":"E_INTERNAL","message":"Error: boom"}}
{"t":"bridge","rid":"b1","api":"fetch","args":{"url":"http://127.0.0.1:8787/v1/feed?page=1"}}
```

规则与实现要点：

1. **同一实例同时只跑一个 invoke**，其余排队（引擎内部一条串行队列）；`bridgeResult` 不进队列，
   `rid` 一到就唤醒挂起的桥调用。
2. 未知 `t` 直接忽略；坏 JSON 行忽略（不炸进程）。
3. **引擎不自造错误码**：`error.code` 只允许 SPEC 4.4 的 10 个字符串。
4. 宿主 `bridgeResult` 回 `ok:false` 时，引擎把 `error` 包成**带 `.code` 的 Error** 抛回插件
   （插件可以 `try/catch` 再决定怎么降级）。
5. 无 `load` 就 `invoke` → `E_PARSE`；方法不在四方法内或插件没实现 → `E_UNSUPPORTED`。

## 沙箱边界

上下文里只有：`Source`、`bridge`、`console`（映射到 `bridge.log.write`）、`JSON`（上下文自带的，
不注入宿主对象，避免跨 realm 对象外泄）。

`fetch` / `XMLHttpRequest` / `require` / `process` / `importScripts` / `WebAssembly` 都不存在；
`eval` 与 `Function` 被**显式置空**，另外 `vm.createContext(..., {codeGeneration: {strings: false, wasm: false}})`
在 V8 层再关一次字符串代码生成——两层都过不去才叫关掉。

> **注意**：`node:vm` 不是安全边界（Node 官方文档明说）。这里的目的是"插件只能看到四个全局"，
> 不是抵抗恶意代码。真正的隔离靠 Android 上的 WebView 池 + 桥白名单（SPEC 第 5/6 章）。

## bridge 归属

| 方法 | 谁实现 |
|---|---|
| `bridge.fetch` | **宿主**（hosts 白名单、限速、重试、Cookie 都在宿主侧） |
| `bridge.store.get/set/remove` | 宿主 |
| `bridge.log.write` | 宿主（引擎把 `console.*` 也导到这里） |
| `bridge.auth.openLogin/status` | 宿主 |
| `bridge.now()` | 宿主（引擎**不**自己 `Date.now()`，保证插件与宿主时钟一致） |
| `bridge.crypto.digest/hmac` | **引擎内**用 `node:crypto` 算（`sha256` / `sha1` / `md5` / `sha384` / `sha512`），返回 hex |

线上 `api` 用的是宿主白名单的**短名**（与 `packages/park_runtime/lib/src/bridge.dart` 的
`kBridgeApis` 完全一致）：`fetch` / `store.get` / `store.set` / `store.remove` / `log.write` /
`auth.openLogin` / `auth.status` / `now`。

> `crypto.digest` / `crypto.hmac` 在运行时白名单里也有，但**本引擎不转发**这两个——
> 按任务约定在引擎内用 `node:crypto` 直接算，少一次跨进程往返，宿主看到的 `bridge` 里永远不会出现它们。
> 将来若要让宿主统一记账（审计签名调用），把这两个改回 `bridgeCall('crypto.digest', …)` 即可。

## 错误映射

| 情况 | 结果 |
|---|---|
| 插件 `throw new Error(...)` | `{code:"E_INTERNAL", message:"<栈首行>"}` |
| 插件 `throw {code:"E_AUTH", message}` 且 code 在冻结表内 | 原样透传 `{code, message}` |
| 插件的 code 不在冻结表内 | `E_INTERNAL` + 栈首行 |
| 返回体不能 `JSON.parse(JSON.stringify(x))`（函数 / bigint / 顶层 undefined） | `E_PARSE` + 字段路径 |
| `main.js` 没有调用 `Source.register` | `loaded` + `ok:false` + `E_PARSE: main.js did not call Source.register` |
| `main.js` 不存在 | `loaded` + `ok:false` + `E_NOTFOUND` |
| `main.js` 语法错 | `loaded` + `ok:false` + `E_PARSE` + 栈首行 |

## probe 用法

```bash
# 起服务 + load + feed 两页（comic）
node harness/probe.mjs fixtures/plugins/com.demo.comic

# 三媒体插件按类别路由
node harness/probe.mjs fixtures/plugins/com.demo.multi --kind novel

# 指定端口（默认 0 = 让 mock-server 自己挑，避免和手起的 8787 抢）
node harness/probe.mjs fixtures/plugins/com.demo.comic --port 8790

# 顺手验证错误路径：插件把 403 映射成 E_BLOCKED
node harness/probe.mjs fixtures/plugins/com.demo.comic --inject '{"fail":"403"}'
```

输出形如：

```
[probe] mock-server http://127.0.0.1:43379
[probe] plugin fixtures/plugins/com.demo.comic
[probe] loaded ok
feed page=1: items=2 next="2"
  - comic-1  深空拾荒者  [comic]
  - comic-2  城市回声  [comic]
feed page=2: items=2 next=null
  - comic-3  雾海灯塔  [comic]
  - comic-4  像素农场  [comic]
[probe] PASS
```

`PASS` 条件：两次 invoke 都 `ok`，且第一页 `next === "2"`、第二页 `next === null`。
`--inject` 让它故意失败时退出码为 1（这是正确行为，不是脚本坏了）。

probe 里的宿主是**最简实现**（`http.request` 直连、内存 store、`now` 用 `Date.now`），
只为自检；真正的 `SourceBridge`（hosts 校验 / 并发 4 / 最小间隔 150 ms / 超时 15 s /
5xx 重试一次 / `Retry-After`）在 `packages/park_runtime`。
