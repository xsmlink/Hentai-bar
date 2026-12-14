# com.demo.multi

三媒体源 fixture 插件：**真 JS**（`source.json` + `main.js`），只与本地 mock-server 通信。

## 契约要点

- `Source.register({feed, search, detail, chapter})` 四方法全实现；只使用 `Source` / `bridge` / `console` / `JSON`。
- 网络一律走 `bridge.fetch`；`hosts` 只有 `["127.0.0.1"]`；`apiVersion: 1`；`entry: "main.js"`；
  `capabilities` 四个布尔全 `true`。`mediaKind` = `["comic","novel","video"]`。
- baseUrl 固定写法（宿主 smoke 会先把真实地址写进 store）：

```js
const base = (await bridge.store.get('baseUrl')) || 'http://127.0.0.1:8787';
```

## 故障注入透传

`filter.fail` / `filter.delay` / `filter.badjson` / `filter.oversize` 任一非空，就原样拼到请求 URL 的
query 上。`search` / `detail` 从 `filter` 或可选入参取；`chapter` 没给 filter 时退回
`bridge.store.get('inject')`（smoke 走这条路径）。对应 mock-server 行为见
[`../../mock-server/README.md`](../../mock-server/README.md)。

## 类别路由

`filter.kind` 决定请求哪一套数据（缺省 `comic`，非法值回退 `comic`）：`feed` / `search` 走
`/v1/feed?kind=` / `/v1/search?kind=`；`detail` / `chapter` 不需要 kind（章节 id 自带前缀）。

```bash
node harness/probe.mjs fixtures/plugins/com.demo.multi                 # comic（缺省）
node harness/probe.mjs fixtures/plugins/com.demo.multi --kind novel    # novel 两页
node harness/probe.mjs fixtures/plugins/com.demo.multi --kind video    # video 两页
```

## 验证

```bash
# 终端 A（也可让 probe 自己起服务，见 ../../harness/README.md）
cd fixtures/mock-server && dart pub get && dart run bin/server.dart --port 8787
# 终端 B
node harness/probe.mjs fixtures/plugins/com.demo.multi
```

`feed({page:1})` 返回 `items`（2 部作品）与 `next: "2"`；`feed({page:2})` 返回第二页且 `next: null`。
