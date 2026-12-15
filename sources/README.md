# 源清单（由用户自行选择安装）

App **不再自带任何源**。这里放两份源清单，你在 App 里填索引地址后自己挑。

| 清单 | 内容 | 原始地址 |
|---|---|---|
| `venera/index.json` | 49 个 Venera 漫画源（{name,url,key,version}） | 本仓库 raw 地址 |
| `hentaipark/index.json` | 102 个 Hentai-Park 自带源（`assets/sources/*.js`） | 本仓库 raw 地址 |

## 怎么用

1. 打开 App → 我的 → 站点（或 源与插件）
2. 点右上角 🔗「源索引地址」，填：
   - Venera 漫画源：`https://raw.githubusercontent.com/xsmlink/Hentai-bar/main/sources/venera/index.json`
   - HentaiPark 源：`https://raw.githubusercontent.com/xsmlink/Hentai-bar/main/sources/hentaipark/index.json`
3. 回到列表，逐个点「安装」（只会下载你点的那个脚本）

> 两个清单的脚本都指向上游仓库的 raw 地址，本仓库只存清单，不复制脚本；
> 上游更新后重新拉索引即可看到新版本。

## 说明

- Venera 源是 `class X extends ComicSource` 的格式，App 的 WebView 运行时直接跑。
- Hentai-Park 源是 Park 格式（`assets/sources/*.js`），装进来后走同一套运行时；
  若某个源用了 Park 目前未实现的宿主 API，会在源管理页显示失败原因。
- 想自己加源：按 `{name,url,key,version}` 拼一条，放进你自己的 index.json 即可。
