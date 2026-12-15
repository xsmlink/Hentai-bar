# P3 进度：工具链、存储层与 Flutter 壳

> 时间：2026-12-14 ｜ 阶段：**P3 进行中** ｜ 目标（SPEC 0.3）：书架 / 历史 / 下载队列 / 设置页 + Token
> 前置：`docs/p1-notes.md`、`docs/p2-notes.md`

---

## 1. 工具链（本机 aarch64 / proot 实操记录）

官方 Flutter Linux 发行包**只有 x86_64**，`storage.googleapis.com` 与镜像都没有 arm64 产物
（`releases_linux.json` 里 arm64 条目为 0）。本机按下面的方式跑起来了，`flutter test` 与
`flutter build apk` 都用这条路：

| 步骤 | 命令 / 说明 |
|---|---|
| 1 | 下载官方 `flutter_linux_3.50.3-stable.tar.xz`（1.52 GB），解包到 `/opt/flutter` |
| 2 | 官方包自带的 `bin/cache/dart-sdk` 是 x86_64 → **换成 arm64 Dart 3.14.3**：`mv bin/cache/dart-sdk{,.x64} && ln -s /opt/dart-sdk bin/cache/dart-sdk`（版本号完全一致，工具链自检通过） |
| 3 | 删掉 x64 的 `flutter_tools.snapshot` 与 `.stamp`，`flutter` 首次运行会用 arm64 Dart 重新编译工具（约 40 s） |
| 4 | `flutter config --android-sdk /opt/android-sdk`；`apt install unzip zip xz-utils`（Flutter 解包引擎产物需要 unzip） |
| 5 | JDK 17：`apt install openjdk-17-jdk-headless`；若 dpkg 报 `man1` 目录缺失，`mkdir -p /usr/share/man/man1 && dpkg --configure -a` 后重装 |
| 6 | Android SDK：cmdline-tools 11076708 + `platform-tools` `platforms;android-36` `build-tools;36.0.0`（Flutter 3.50.3 要求 SDK 36） |
| 7 | 环境写进 `~/.bashrc`：`JAVA_HOME`、`ANDROID_HOME`、`ANDROID_SDK_ROOT`、`PUB_HOSTED_URL`、`FLUTTER_STORAGE_BASE_URL`、`PATH` |

产物：`/opt/flutter`（3.50.3 / Dart 3.14.3）、`/opt/android-sdk`（SDK 36 + build-tools 36 + platform-tools）、
`/opt/dart-sdk`（arm64，Flutter 与独立 Dart 共用同一份 3.14.3）。

> 已验证：`flutter --version` ✓、`flutter doctor`（Android toolchain ✓，许可已接受）、
> `flutter create` ✓、`flutter test` ✓（默认 widget test 全绿）、`flutter build apk --debug` 见 §4。
> 注意：`platform-tools/adb` 是 x86_64 二进制，本机跑不起来（`flutter devices` 会报错）；
> 只影响「连设备/安装」，不影响构建 APK。

## 2. P3-a 存储层：`packages/park_data`

| 项 | 内容 | 证据 |
|---|---|---|
| 表 | 9 张：sources / works / work_alias / chapters / progress / favorites / downloads / history / kv + `works_fts` | `PRAGMA user_version = 1` |
| 键 | works UK(source_id, remote_id)、chapters UK(work_id, remote_id)、progress/favorites PK(work_id)、kv PK(ns,key) | schema 测试 5 条 |
| 迁移 | 只做加法；v2 空迁移 + 回读断言（收藏/进度行数不变） | migration 测试 2 条 |
| DAO | upsert 幂等、章节按 index、进度三选一不截断、收藏/历史/ KV | dao 测试 10 条 |
| FTS5 | contentless + `contentless_delete=1`；写入/查询复用 `park_media.bigrams/ftsQuery` | fts 测试 9 条（`深空`/`拾荒`/`空拾` 命中） |
| 备份 | 冻结格式，收藏并集、进度取 `updatedAt` 新者、导出不含 cookie/token/secret | backup 测试 8 条（往返 diff 为空） |
| 偏好落盘 | `DriftHostPreferencePersistence` 接 `park_runtime.HostPreferencePersistence` | host_preference 测试 5 条 |

`dart test` **39 条全绿**；五包合计 **280 条**（60 + 97 + 45 + 39 + 39）。

## 3. P3-b Flutter 壳：Token + 四页

| 项 | 内容 | 证据 |
|---|---|---|
| Token | `lib/ui/tokens/` 9 个文件：间距 4–32、圆角 12/10/8/16、字号 11–30、行高 1.5 / 阅读器 1.7–1.9、层级、动效 220 ms + 180 ms/8 dp、6 套强调色 | 十六进制色值只在 `color_tokens.dart` |
| 主题 | 深色默认，`ColorScheme.fromSeed`，靛青/黛青/苔绿/绛紫/琥珀/石墨 | `theme_test.dart`：切强调色 → `primary` 变化 |
| 路由 | `/shelf` `/history` `/downloads` `/settings` + `/settings/<slug>` 深链 | `routes_test.dart` |
| 四页 | 书架（收藏/最近两个 Tab、网格↔列表、空态「去装源」）、历史（倒序 + 清空二次确认）、下载（三段 + 暂停/重试/清理）、设置（外观/阅读/网络/存储/备份/关于，全部写 `SettingsRepository`） | 4 个 page widget 测试 |
| 分层 | `domain/` 只有接口与实体（复用 `park_protocol`），`data/fake/` 内存实现；UI 不 import drift/http | 依赖方向 grep 测试 |

`flutter analyze` **0 issue**，`flutter test` **36 passed**。

> Flutter 3.50.3 已把 Material 组件包改名为 `package:material_ui/material_ui.dart`
> （模板自带该依赖），壳内统一用这个 import。

## 3.1 APK（本机能出什么）

本机是 aarch64，而 Android 工具链的关键二进制全是 x86_64：

| 二进制 | 处理 | 结果 |
|---|---|---|
| `aapt2` | 解出 x86_64 版本 + `qemu-x86_64-static` + x86_64 glibc 前缀（`/opt/x86_64-root`），Gradle 里 `android.aapt2FromMavenOverride` 指向包装脚本 | ✅ 资源编译通过 |
| NDK `llvm-strip` | 换成 `aarch64-linux-gnu-strip` 包装 | ✅（否则 debug APK 会到 1.4 GB） |
| `gen_snapshot`（AOT） | x86_64 二进制走 qemu → **SIGSEGV（-11）**，换 `QEMU_CPU=max` 仍崩 | ❌ release/profile 不可行 |

因此本机产出的是 **debug 引擎 + strip + 重签**的 arm64 APK：

```bash
bash tools/build_apk.sh                       # 约 40 s，产出 42 MB APK
# 已复制到手机：/sdcard/Download/DSH-Go/park_app-arm64-debug.apk（42 MB，debug 证书签名）
```

真正的 release 包用 `.github/workflows/release-apk.yml`（GitHub x86_64 runner，`workflow_dispatch` 或打 tag 触发）。
本机 `adb` 也是 x86_64，装不了也连不上设备：安装请用手机文件管理器点开 APK。


## 3.2 P3-c/d 第二批：全链路打通（2026-12-14）

参考基线与差距矩阵见 `docs/reference-gap-matrix.md`。本批交付的是**第一条真实用户路径**，
不再是四个互不相通的演示页。

| 项 | 内容 | 证据 |
|---|---|---|
| 持久化 | `main.dart` 启动即打开 drift 真库（`path_provider` 应用私有目录）；打开失败回退内存库 | `persistentStorageProvider` |
| 装配 | `app/repository_providers.dart` 唯一 Composition Root；UI 不感知存储方式 | `architecture_test` |
| 内容会话 | `ContentSession` 抽象；`DemoContentSession` 改为注册表，发现/搜索每条种子都能打开 | `test/flows` |
| 导航 | 五入口：发现 / 搜索 / 书架（收藏·最近·历史）/ 下载 / 我的 | `routes_test` |
| 发现页 | 继续看、分类、最新更新、榜单、下拉刷新、骨架屏、失败重试 | 7 条 widget 测试 |
| 搜索页 | 历史 chips、筛选、按源分组↔合并、单源重试、「N 个源仍在搜索」、分页 | 9 条 widget 测试 |
| 详情页 | 封面、标题、标签、简介折叠、章节正/倒序、开始/继续阅读 | 流程测试 |
| 阅读器路由 | 按 `mediaKind` 路由到漫画/小说/视频；`PopScope` + 统一返回键 | 流程测试 |

**真实操作路径测试** `test/flows/discovery_to_reader_flow_test.dart`：
发现 → 详情（章节 · 3）→ 漫画阅读器 → 返回 → 详情 → 小说阅读器，全部由真实控件驱动（122 条全绿）。

**本批修掉的真机缺陷**
1. 阅读器没有可见返回入口：漫画阅读器无 AppBar，用户会被困在页里 → `PopScope` 兜系统返回 + 路由层统一返回键。
2. 发现种子 id 与内容库不一致，点开详情直接失败 → 单一事实源（种子登记进会话）。

**门禁经验（已固化到本地流程）**
CI 的「依赖与静态检查」在跑测试**之前**先 `flutter analyze`，且把 warning 当失败。
本地只跑 `flutter test` 会漏掉未使用 import 这类问题 → 提交前必须 `flutter analyze && flutter test`。


## 3.3 P3-d：视频一等媒体 + 站点货架 + 真实源目录（2026-12-14）

### 真实源能跑通（不是虚构种子）

用户的源索引是 **Venera `ComicSource` 脚本**（`index.json` 的 49 个漫画源：`{name,url,key,version}`），
不是 Park 原定的 `Source.register` 协议。结论：**不改源，写转换器**——壳只认一套协议。

`harness/venera_adapter.js` 只提供源真正用到的 5 个宿主原语，把源适配成 Park 协议：

| 源用到的 | Park 对应 |
|---|---|
| `Network.get/put/delete` → `{status, body}` | `bridge.fetch` → `{status, text}` |
| `loadData/saveData/deleteData`、`loadSetting/saveSetting` | 每源 `bridge.store`（源当同步用 → 宿主预取灌内存、写异步落盘） |
| `Convert.encodeUtf8/encodeBase64` | 适配器内置纯 JS |
| `explore[i].load(page)` / `search.load` / `comic.loadInfo` / `comic.loadEp` | `feed` / `search` / `detail` / `chapter` |

**证据**：`node harness/probe_venera.mjs`——真实 Lanraragi 源一个字不改，8 项断言全绿
（四方法、`stars` 透传、`Map` 章节 展开、分页游标落 store）。已纳入 `tools/run_all_tests.sh`，CI 守护。

### 视频（参考 Han1meViewer / Hentai-Park）

- `VideoDetailPage`：海报位 + 续播标签「继续播放 第 N 集 · mm:ss」+ **选集网格**（集数/标题/时长）+ 稍后观看；路由按 `mediaKind=video` 自动进入
- `WatchListRepository`：稍后观看 / 观看历史 / 续播位置（按秒，SPEC 8.3）
- 真实操作路径测试 `test/flows/video_flow_test.dart`：发现 → 视频详情（续播标签 + 当前集高亮 + 时长）→ 播放器 → 返回

### 发现页（照 Hentai-Park：分类 → 站点行 → 作品横滑）

- `DiscoveryFeed.shelves()`：`latest` 按源分组的视图，不改仓库契约（原 16 条页面测试继续成立）
- 每源一行货架（行头：图标 + 源名 + 进入）；卡片复用 `cardFor`，货架内不再重复显示源名

### 源目录（用户的真实索引）

- `HttpCatalogRepository`：解析 49 条 `{name,url,key,version}`，安装时下载脚本到应用私有目录
- **索引地址不写死在壳里**（SPEC 18.2）：`--dart-define=PARK_CATALOG_INDEX=…` 构建时注入；
  未注入时用打包的离线快照 `assets/venera_index.json`（49 个源仍可装）
- `SourcesPage`：安装 / 卸载；书架「去装源」真的进源页
- CI：`ci_guard` 豁免 `apps/*/assets/*.json`（用户自己的源目录数据，属规则1 明确豁免的配置文件）

### 待确认

| # | 位置 | 默认值 | 说明 |
|---|---|---|---|
| Q1 | 源索引地址 | 构建参数注入 | 要在 release 包里带实时索引，需要在仓库 Settings → Secrets 加 `PARK_CATALOG_INDEX`（当前 token 无 `Secrets` 权限，没代劳） |
| Q2 | 安装源后的运行 | 演示库 | 源装好后的真实 `feed/search` 走 `RuntimeHost` + `loadVenera`，接线在下一步 |
| Q3 | Venera 宿主原语 | 只实现源用到的 5 个 | 其余（评论/收藏同步/标签翻译）按源实际需要再加，先不铺开 |

**门禁经验（本轮）**：本地必须 `flutter analyze && flutter test` 后再提交；探针/ mock 要**自带、不依赖外部进程**（`pkill -f` 曾把自己的 shell 一起杀掉）。


## 3.4 P3-e：按参考截图重做视频详情（2026-12-14 晚）

| 项 | 实现 |
|---|---|
| 选集 | 每 30 集一段的分段 chips（1-30 / 31-60…）+ 数字方块网格，当前集反色高亮 |
| 主行动区 | 「继续播放 第 N 集 · mm:ss」+ 下载圆钮；下面四个快捷入口（稍后观看 / 全 N 集 / 剧评 / 相关） |
| 元信息 | 标签 · 全 N 集 · ★评分（源给了才显示） |
| 路由 | `mediaKind=video` 自动进 `VideoDetailPage`，不再套漫画的章节列表 |
| 回归 | 视频流程测试改断言数字网格 + 高亮颜色；128 条全绿 |

发布：`v0.3.1-p3`（APK 23.53 MB，sha256 `90751889…`）。


## 3.5 P3-f：播放器胶囊工具条 + 看图模式（2026-12-14 夜）

| 项 | 实现 | 证据 |
|---|---|---|
| 播放器 | 底部两个半透明胶囊：左（播放/暂停 · 后退10s · 前进10s · 时间），右（倍速 · 画质 · 字幕 · 下一集）；进度细轨 + 小圆点；顶部只留标题（画质/字幕去重） | 13 条播放测试 |
| 看图模式 | `ImageGalleryPage`：横向逐张、双指缩放、顶部计数与保存、底部缩略图快跳、单击隐藏控件 | 3 条测试 |
| 入口 | 漫画详情底栏「看图」（仅 comic）；路由 `/gallery/<src>/<work>/<chapter>` | 流程测试 |
| 令牌 | 阅读器底色/蒙层进 tokens（`readerBackdrop`/`readerChrome`） | `architecture_test` |

全套 **131 条**通过。


## 3.6 P3-g：把真实源接进 App（WebView 运行时）

| 件 | 作用 |
|---|---|
| `runtime/source_engine.dart` | 引擎抽象（load / invoke / dispose）；平台无后端时抛 `EngineUnavailable` |
| `runtime/webview_source_engine.dart` | 无头 WebView 里跑「适配器 + Venera 源脚本」；`bridge.fetch/store/log/now` 走 JS 通道回宿主执行；逐源记录访问过的域 |
| `runtime/runtime_content_session.dart` | 引擎结果先过 `Schema.validate`（失败 `E_PARSE` 带字段路径）；detail 缓存、章节元数据回填（`<comic>/<ep>` 复合 id） |
| `runtime/routing_content_session.dart` | 演示源走内置库；已安装源走运行时；未安装 → `E_NOTFOUND`「先去源与插件装一下」 |
| providers | `contentSessionProvider` = RoutingContentSession + WebView 引擎工厂 |

**测试**：运行时与路由 12 条（形状不合法 → `E_PARSE`、媒体类型不符 → `E_PARSE`、源报错原样上抛、
同源会话复用、未安装源提示、dispose 透传）。全套 **143 条**通过。

**依赖变更**：`flutter_inappwebview` → 官方 `webview_flutter`。
原因：inappwebview 的 Android Gradle 脚本用了已废弃的 `proguard-android.txt`，
与 Flutter 3.50 的 AGP 冲突，`assembleDebug` 直接失败；官方包无此问题。

**已知边界（待真机确认）**

| # | 边界 | 现状 | 收紧方式 |
|---|---|---|---|
| B1 | Venera 源不声明 `hosts` | 目前 http/https 全放行，逐源记录访问域 | 源加 hosts 声明后走白名单校验（`SourceBridge` 已有实现） |
| B2 | 无头 WebView 兼容性 | Dart 侧协议与路由已有测试；真机 JS 通道未验证 | 装机后点开一个源试 feed，失败按日志定位 |
| B3 | 本机 arm64 无法跑 CMake | 带原生插件的包只能由 CI 产出 | CI（x86_64）出包；本机只跑 analyze/test |


## 3.7 P3-h：漫画真实位图渲染（2026-12-15）

此前阅读器用的是合成解码器（只有几何、没有画面）。这一版把「真源 → 真图」接通：

| 件 | 作用 |
|---|---|
| `media/image/network_image_decoder.dart` | 按页 URL + 源给的 headers 下载 → `instantiateImageCodec` 解码成 `ui.Image`；失败映射 `E_NETWORK` / `E_TIMEOUT` / `E_PARSE` |
| `DecodedImage.raster` | 解码结果带上位图；合成解码器仍为 null（测试/演示不画图） |
| `ImagePipeline` | 位图随几何一起带出，**缓存命中也能画**（几何进 LRU，位图单独存一份） |
| `MediaPageTile` | `drawImageRect` 只画属于该切片的那几行，并裁掉首片顶白边 / 末片底白边 |
| `ReaderRouter` | 按页 URL 选解码器：`http(s)` → 真实下载解码；`synthetic://` → 合成 |

**测试**：3 条（位图随管线传递、有无位图的占位逻辑、非 http 地址拒绝）。全套 **146 条**通过。

**测试经验（已写入用例注释）**：`testWidgets` 里解码图片必须放在 `tester.runAsync` 内，
否则假时钟不推进引擎解码回调，用例会挂死到超时（现象是 flutter_tester 被 SIGTERM）。


## 3.8 P3-i：视频真实播放 + 源管理页诊断（2026-12-15）

### 视频：从「假控制器」到真播放

之前 `ReaderRouter` 一律用 `FakePlayerController`，等于视频永远播不出来。现在：

| 件 | 作用 |
|---|---|
| `media/video/default_player.dart` | 按流地址选实现：`http(s)` → `VideoPlayerAdapter`（真播放）；`synthetic://` → 假控制器（演示/测试） |
| `ReaderRouter` | 用 `defaultPlayerFor(source)`；测试仍可注入自己的工厂 |

换 media_kit（SPEC 1.1 的接口先行要求）时只改 `default_player.dart` 一处，调用方零改动。
3 条测试：http 流→真实、演示流→假、混合流里有 http 即真实。

### 源管理：看得见运行时在干什么

对应 Hentai-Park「我的 → 站点」。

| 件 | 作用 |
|---|---|
| `runtime/source_diagnostics.dart` | 按源记录：访问过的域（去重）、日志环形 50 条、最近错误码+人话、状态 idle/ok/error；`ChangeNotifier` |
| `WebViewSourceEngine` | 汇报 hosts / log / error；`providers` 注入 diagnostics |
| `SourcesPage` | 已安装源显示状态、访问过的域、最近错误、可展开日志；**卸载二次确认**（删脚本，Cookie 与设置保留） |

8 条测试：诊断状态机、域去重、日志环形上限、变更通知；页面安装、诊断展示、卸载确认（取消不调用仓库）。

全套 **157 条**通过。


## 3.9 P3-j：订阅追更（2026-12-15）

对应 Hentai-Park「收藏 → 更新」。

| 件 | 作用 |
|---|---|
| `domain/models/subscription.dart` | 关注的某部作品 + 上次章节数 + 最新章标题 + `hasUpdate`；自带 JSON 往返 |
| `SubscriptionsRepository` | 只负责存/取/标记检查结果，不做联网（联网检查在上层） |
| `DriftSubscriptionsRepository` | 整体存 `kv(ns='app.subs', key='list')` 的 JSON 数组；不改表结构、不影响备份格式 |
| `SubscriptionsController.checkUpdates()` | 逐个用 `ContentSession` 拉详情比对章节数；**单源失败只跳过该条** |
| 书架第四页「订阅」 | 有新章的置顶并标「有新章 · 第 N 话」，可「检查更新」、可取消订阅 |
| 详情页 | AppBar 订阅开关（状态与回调由路由注入） |

**测试**：4 条页面用例（空态、有新章标记、取消订阅、检查更新后标记）。
全套 **164 条**通过。

**过程中被测试抓到的真 bug**：我加第四页时把「订阅」页插到了 Tab 与内容顺序不一致的位置，
「最近阅读」点开看到的是订阅页——`shelf_page_test` 立刻红了，按 Tab 顺序修正后通过。


## 3.10 P3-k：搜索接真实源（2026-12-15）

之前搜索页只搜本地虚构种子。这一版把「已安装的源」接进聚合搜索：

| 件 | 作用 |
|---|---|
| `ContentSession.search` | 统一口子：演示库按标题/标签过滤；运行时走引擎 `search` + 形状校验 |
| `CatalogSearchRepository` | 对**已安装且启用**的源逐个搜索、按源分组；单源失败只该源失败；游标即页码 |
| providers | `searchRepositoryProvider` 改为真实聚合；没装源时返回空，页面走「去装源」空态 |

5 条测试：只搜已安装源、单源失败隔离、`sourceId`/`mediaKind` 筛选、无源空结果、单源重试。

全套 **169 条**通过。


## 3.11 P3-l：源自检（2026-12-15）

装完源后第一道验证：在「源与插件」里点每张卡的**自检**，依次跑 `feed → 第一条详情`，
把结论写在卡片上（并写进源诊断日志）：

- 通过：`自检通过：feed N 条 · 《标题》M 章 · 耗时 ms`
- 失败：带错误码的人话（`E_NOTFOUND` feed 为空 / `E_TIMEOUT` 超时 / `E_PARSE` 形状不对…）

实现：`runtime/source_probe.dart`（纯逻辑，4 条单测）+ 源管理页按钮与结果行（1 条 widget 测试）。
全套 **189 条**通过。


## 3.12 P3-m：真实下载接线（2026-12-15）

之前队列挂的是假传输。这一版把「真实传输」接上：

| 件 | 作用 |
|---|---|
| `data/download/chapter_url_resolver.dart` | `chapterKey = src\|work\|chapter` → 用内容会话取该章每页 URL（同章缓存） |
| `data/download/lazy_transport.dart` | 库先建队列时要 transport，而真实传输依赖「读到索引地址后才有的会话」→ 桥接占位，注入后立刻走真实 HTTP |
| `main.dart` | 读到索引地址后建 `RoutingContentSession`，用它的解析器注入 `HttpRangeTransport`；同一会话也覆盖给 providers |
| 详情页 | 新增「下载本章」：解析页数 → 入队（带 chapterId）→ 提示「已加入下载（N 页）」 |

**测试**：3 条详情页流程（收藏/订阅/下载本章）+ 既有 187 条，共 **190 条**全绿。

## 4. 待确认清单（P3）

| # | 位置 | 默认值 | 理由 |
|---|---|---|---|
| Q1 | Flutter 官方 arm64 缺失 | 用 arm64 Dart 替换 `bin/cache/dart-sdk` | 版本号与官方包完全一致；否则只能跑 x86 模拟器 |
| Q2 | `works.tags` 列 | 新增可空 JSON 列 | 9.2 DDL 没有该列，但 9.1 要求 FTS 索引 tags；属 9.3 允许的加法 |
| Q3 | FTS `contentless_delete=1` | 开启 | 无此选项 contentless 表不能按 rowid 覆盖，重索引清不掉旧标题 |
| Q4 | `history` 主键 | `work_id` PK + `idx(last_at)` | 9.1 未声明键，记录历史需幂等 |
| Q5 | 备份 `settings` 合并 | 本地优先、只补缺 | 9.3 未定义冲突策略 |
| Q6 | adb 不可用 | 只做构建产物，不做设备安装 | platform-tools 无 arm64 linux 二进制 |
| Q7 | release AOT | 本机出 debug+strip 重签包，release 交给 CI | gen_snapshot x64 在 qemu 下 SIGSEGV |
| Q8 | CI 扫描范围 | 排除 `apps/*/android|ios|web|...`、`*.iml`、`gradlew`、`apps/*/analysis_options.yaml` | flutter create 脚手架的命名空间 URL 与 gradle 地址不属于「壳代码」 |

## 5. 复现

```bash
export PATH="/opt/flutter/bin:$PATH"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-arm64
export ANDROID_HOME=/opt/android-sdk ANDROID_SDK_ROOT=/opt/android-sdk
export PUB_HOSTED_URL=https://pub.flutter-io.cn FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn

cd /root/workspace/repo/apps/park_app
flutter analyze && flutter test
flutter build apk --debug       # 首次会下载 Gradle 依赖（约 1.7 GB 缓存）
```

## 6. 下一步

1. 读完 `ui-dev` 的四页与 Token，接 `park_data` 的真仓库（替换 fake）。
2. 媒体管线：图片解码/分页/漫画纵向阅读器、小说排版阅读器、video_player 抽象（P3 后半）。
3. 下载队列 + CBZ 导出（复用 `park_media.cbzFileName` 与 `park_data.downloads`）。
4. 出可安装 APK 放到 `/sdcard/Download/DSH-Go/`（本机 adb 不可用，需手动安装）。
