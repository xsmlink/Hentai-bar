/// `srcli new` 的骨架模板。
///
/// 纪律：生成出来的东西必须**立刻能过 `lint`**（hosts 为空时只有 1 条 warning，
/// 提示补全白名单），所以这里的每一行都受 `lint` 规则与 CI 三条规则约束。
library;

import 'dart:convert';

const JsonEncoder _pretty = JsonEncoder.withIndent('  ');

/// 默认版本号。
const String kTemplateVersion = '0.1.0';

/// 默认媒体类型（骨架只开漫画；README 里写清怎么改）。
const List<String> kTemplateMediaKinds = <String>['comic'];

/// 生成 `source.json` 内容（合法 manifest；`hosts` 故意留空等作者补全）。
String buildSourceJson(String id, {String? name, String? version}) {
  final Map<String, Object?> manifest = <String, Object?>{
    'id': id,
    'name': name ?? id,
    'version': version ?? kTemplateVersion,
    'apiVersion': 1,
    'mediaKind': kTemplateMediaKinds,
    'entry': 'main.js',
    'hosts': <String>[],
    'capabilities': <String, Object?>{
      'feed': true,
      'search': true,
      'detail': true,
      'chapter': true,
    },
  };
  return '${_pretty.convert(manifest)}\n';
}

/// 生成 `main.js` 内容：四个空实现 + bridge API 说明。
String buildMainJs() => r'''
// main.js — 源插件入口（协议 v1，见 docs/spec/SPEC.md 第 4 章）。
//
// 插件侧只有四个全局：Source / bridge / console / JSON。
// 其它宿主 API 一律不存在，禁用清单由 `srcli lint` 检查（见 README）。
// 取数据只走宿主桥（白名单见 docs/contracts/p1-api.md 2.1）：
//
//   await bridge.fetch({ url, method, headers, body, timeoutMs })
//       -> { status, headers, text }     // 只放行 source.json 里的 hosts
//   await bridge.store.get(key) / set(key, value) / remove(key)
//   await bridge.crypto.digest(algo, text) / hmac(algo, key, text)
//   await bridge.log.write(level, msg)
//   await bridge.auth.openLogin(url) / status()
//   await bridge.now()                    // 取时间只用它
//
// 返回体必须是纯 JSON：不带函数、Date、undefined、二进制。
// 形状不合约是 E_PARSE；抛错用 throw new Error(msg)，
// 或 throw { code: 'E_AUTH', message: '...' }（code 只能用冻结表里的码）。
// 站点地址不写死：跑测试时宿主把 baseUrl 放进 store，
// 生产环境用 source.json 的 hosts 白名单 + 默认地址。

Source.register({
  // 列表：{ items: [Work], next: '2' | null }
  async feed({ page, filter }) {
    return { items: [], next: null };
  },

  // 搜索：{ items: [Work], next: '2' | null }
  async search({ query, page, filter }) {
    return { items: [], next: null };
  },

  // 详情：{ work: Work, chapters: [{ id, title, index }] }
  async detail({ id }) {
    return { work: { id, title: id, mediaKind: 'comic' }, chapters: [] };
  },

  // 章节：
  //   comic -> { kind: 'comic', pages: [{ url }] }
  //   novel -> { kind: 'novel', format: 'text' | 'html', content }
  //   video -> { kind: 'video', streams: [{ url, type: 'hls' | 'dash' | 'mp4' }] }
  async chapter({ id }) {
    return { kind: 'comic', pages: [] };
  },
});
''';

/// 生成 `README.md`：结构、命令、桥 API、上线前清单。
String buildReadme(String id) => '''
# $id

源插件（协议 v1）。本目录由 `srcli new` 生成。

## 结构

```
source.json   # manifest：id / name / version / apiVersion / mediaKind / entry / hosts / capabilities
main.js       # 入口，必须调用 Source.register({ feed, search, detail, chapter })
assets/       # 图标等静态资源（icon.png ≤ 256×256）
README.md     # 本文件，安装页展示
```

## 第一步：补全 source.json

1. `hosts` 现在是空数组 —— 填上插件真正会访问的裸主机名（不带 scheme / 端口 / 路径）。
   `srcli lint` 会对空 `hosts` 报 warning，装包前必须补全。
2. `mediaKind` 按实际支持的类型改：`comic` / `novel` / `video`，可多选。
3. `capabilities` 四个布尔要与 `main.js` 里真实现的方法一致。
4. `name` 是安装页显示名（≤ 40 字）；`version` 用 semver，改代码就要抬版本。

## 第二步：实现四个方法

| 方法 | 入参 | 返回 |
|---|---|---|
| `feed` | `{ page, filter }` | `{ items: [Work], next: '2' \\| null }` |
| `search` | `{ query, page, filter }` | `{ items: [Work], next }` |
| `detail` | `{ id }` | `{ work: Work, chapters: [Chapter] }` |
| `chapter` | `{ id }` | comic / novel / video 三种载荷之一 |

返回体是**纯 JSON**；宿主用 `Schema` 校验，不合约 `E_PARSE`。

## 可用的 bridge（插件侧只有这些）

| 调用 | 返回 | 失败 |
|---|---|---|
| `await bridge.fetch({ url, method?, headers?, body?, timeoutMs? })` | `{ status, headers, text }` | `E_HOST` / `E_NETWORK` / `E_TIMEOUT` / `E_BLOCKED` |
| `await bridge.store.get(key)` / `.set(key, value)` / `.remove(key)` | 值 / `true` / `true` | `E_LIMIT`（> 1 MB） |
| `await bridge.crypto.digest(algo, text)` / `.hmac(algo, key, text)` | hex 字符串 | `E_INTERNAL` |
| `await bridge.log.write(level, msg)` | `null` | — |
| `await bridge.auth.openLogin(url)` / `.status()` | `bool` / `{ loggedIn }` | `E_UNSUPPORTED` |
| `await bridge.now()` | 毫秒时间戳 | — |

插件没有 `fetch` / `XMLHttpRequest` / `require` / `process` / `eval` 这类东西；
出现即 `lint` error。数据请求必须走 `bridge.fetch`，宿主只放行 `hosts` 白名单。

## 命令

在仓库根执行（`.` 指本插件目录）：

```sh
dart run tools/srcli/bin/srcli.dart lint  .                    # 静态检查
dart run tools/srcli/bin/srcli.dart pack  . --out dist        # 打 zip + 出 index 条目
dart run tools/srcli/bin/srcli.dart smoke .                    # 本地 fixture 四链路
```

## 上线前清单

- [ ] `hosts` 已补全，`lint` 零 error 零 warning
- [ ] 四个方法都实现，`smoke` 四链路 × 声明媒体全绿
- [ ] 错误码只用冻结表：`E_NETWORK E_TIMEOUT E_BLOCKED E_AUTH E_NOTFOUND E_PARSE E_LIMIT E_HOST E_UNSUPPORTED E_INTERNAL`
- [ ] `version` 已抬，`pack` 出的 sha256 已填进索引
''';
