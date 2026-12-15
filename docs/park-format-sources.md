# HentaiPark 格式的源（现状与三种接法）

## 现状

- **Venera 格式**（`class X extends ComicSource`）：已支持。`sources/venera/index.json` 里的 49 个源可直接装。
- **HentaiPark 格式**（`Park.register({...})` + `Park.html/Park.crypto/Park.utils`）：
  `sources/hentaipark/index.json` 里的 102 个源属于这种。**当前运行时跑不了**，
  装完点自检会得到明确提示：`这个源是 HentaiPark 格式…`（不是模糊的 Parse 错）。

原因：HentaiPark 的源依赖他们自己的运行时 `assets/runtime/park_runtime.js`（约 73 KB），
提供 `Park.html`（选择器）、`Park.url`、`Park.crypto`、`Park.utils`、`Park.comments`、
`Park.createDomainResolver` 等一整套 SDK。我们只实现了「宿主桥 + 源适配」（fetch/store/注册），没有这套 SDK。

## 三种接法（需要你选一个）

| 方案 | 做法 | 代价 | 授权影响 |
|---|---|---|---|
| A. 只支持 Venera 源（现状） | 继续用 `sources/venera/index.json` | 已有；漫画够用 | 无 |
| B. 自写最小 Park SDK | 覆盖 `Park.error/register/url/html`（选择器子集）/`crypto`/`utils`，够简单源用 | 工作量大，`Park.html` 要移植一个 CSS 选择器实现；复杂源仍可能跑不通 | 无 |
| C. 直接跑他们的运行时 | 把 `park_runtime.js` 作为资产装进 WebView，源脚本照他们方式加载 | 最快通，但要多维护一份 73 KB 运行时 | **AGPL-3.0**：分发会传染到本项目（需把本项目也按 AGPL 开源，或只自己用不分发） |

我的建议：**先 A 跑通漫画链路**（当前已可用），确认 Venera 源在你的手机上自检通过；
之后如果你确实需要 HentaiPark 的那些视频/图站源，再决定走 B（慢但干净）还是 C（快但授权要接受 AGPL）。

需要我动手时，说一声选哪个方案即可。
