# fixtures/mock-server

P1 的**本地假数据服务器**：comic / novel / video 三套 fixture，加四种故障注入。
纯 Dart，**零第三方依赖**（只用 `dart:io` / `dart:convert` / `dart:math`），
对应 `docs/spec/SPEC.md` 第 14.1 节与 `docs/contracts/p1-api.md` 第 4 节。

## 启动

```bash
cd fixtures/mock-server
dart pub get          # 无依赖，不需要联网
dart analyze          # 应当 0 issue
dart run bin/server.dart                 # 默认 8787
dart run bin/server.dart --port 8790
dart run bin/server.dart --port 0        # 随机端口（smoke / probe 用这个）
```

启动后 stdout 只有一行，`--port 0` 时打印的是**真实端口**：

```
listening on http://127.0.0.1:41297
```

`harness/probe.mjs` 与将来 `srcli smoke` 都按这一行解析端口，不要把格式改掉。

## 数据

三套数据各 **4 部作品**，章节 id 形如 `comic-1-c1`，`index` 从 1 起：

| kind | 作品 id | 章数 | 章节 id |
|---|---|---|---|
| `comic` | `comic-1..4` | 3 | `comic-1-c1..c3`（每章 3 页，`/img/comic-1/1..3.png`） |
| `novel` | `novel-1..4` | 3 | `novel-1-c1..c3`（`format: text`，单章内容很小） |
| `video` | `video-1..4` | 2 | `video-1-c1..c2`（`streams[].type` 只用 `hls`） |

形状严格按 SPEC 4.2.1 / 4.3：`title` ≤ 200、`tags` ≤ 20 项、`summary` ≤ 2000、
novel `content` 远低于 512 KB、video 只有 `hls` 流并带 `durationSec` / `poster`。

**URL 一律是绝对地址**：数据里只存 `/img/...`、`/media/...` 路径，响应时按请求的 `Host`
补成 `http://127.0.0.1:<端口>/...`，所以 `--port 0` 也不会出现死链接。

## 路由

| 路径 | 说明 |
|---|---|
| `GET /v1/feed?kind=comic&page=1&size=2` | `{items:[Work], next:"2"\|null}` |
| `GET /v1/search?kind=novel&q=海&page=1` | 同上；`q` 空返回全部；匹配 title / author / tags / summary |
| `GET /v1/detail?id=comic-1` | `{work, chapters}`，章节按 `index` 正序 |
| `GET /v1/chapter?id=comic-1-c1` | comic / novel / video 三种载荷之一（SPEC 4.3） |
| `GET /img/{work}/{n}.png` | 1×1 合法 PNG（70 字节，magic `89504e47`，CRC 正确） |
| `GET /media/{video}/master.m3u8` | 合法 m3u8（3 段 × 6 s）；分片本身不提供 |
| `GET /` | 路由清单（手测用） |

未知路径 / 未知 id 一律 `404` + `{"code":"E_NOTFOUND","message":"..."}`。
所有响应带 `Access-Control-Allow-Origin: *`，方便以后用 WebView 池直连。

### 分页

`page` 从 1 起；**feed 的默认 `size` 是 2**（4 部作品 → 第一页 2 部 `next:"2"`，
第二页 2 部 `next:null`），search 默认 `size` 是 20；显式传 `size` 时按传入值切。
`next` 是下一页页码字符串，最后一页是 `null`——插件只当不透明游标回传即可。

## 故障注入

任一接口都支持，可组合；处理顺序是 **delay → fail → badjson → oversize**。

| 参数 | 行为 | 期望宿主错误码 |
|---|---|---|
| `?fail=403`（或任意 4xx/5xx） | 该状态码 + `Retry-After: 1`，body 为 `{"code":"E_BLOCKED",...}` | `E_BLOCKED` |
| `?delay=35000` | 等 35 s 再正常响应（最长 120000） | `E_TIMEOUT` |
| `?badjson=1` | `200`，body 是非法 JSON 文本 `{"items":` | `E_PARSE` |
| `?oversize=1` | `200`，body 是合法 JSON `{"items":[...]}`，约 **2.07 MB** | `E_LIMIT` |

要点：

- `delay` 是**每个请求独立处理**的，慢请求不会堵住其它请求（并发验证要用）。
- `badjson` 的 body 故意半截，用 `JSON.parse` 一定抛 `SyntaxError`；插件侧要是把
  parse 失败转成 `E_PARSE`，插件自己就能给出可读错误（本仓库四个 fixture 插件这么做）。
- `oversize` 是**合法** JSON，用来触发宿主 `kMaxResultBytes = 2 MB` 的 `E_LIMIT`，
  不是 `E_PARSE`；条数约 3733 条，别在壳里做截断。

手测（本机没有 curl，用 node）：

```bash
node -e "require('http').get('http://127.0.0.1:8787/v1/feed?kind=comic&fail=403',r=>{console.log(r.statusCode,r.headers['retry-after']);r.resume()})"
node -e "require('http').get('http://127.0.0.1:8787/v1/feed?badjson=1',r=>{let d='';r.on('data',c=>d+=c);r.on('end',()=>{try{JSON.parse(d)}catch(e){console.log('E_PARSE')}})})"
```

## 与其它目录的关系

- `fixtures/plugins/*` 的四个插件把 mock-server 当数据源（baseUrl 走 `bridge.store.get('baseUrl')`）。
- `harness/engine.js` + `harness/probe.mjs` 是桌面自检用的引擎壳；`probe.mjs` 会自己起一个
  `--port 0` 的 mock-server，因此不会和手起的 8787 抢端口。
- 将来 `tools/srcli` 的 `smoke` 用同一套接口跑「12 条主路径 + 4 条错误路径」。
