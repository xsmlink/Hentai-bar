# 源插件阅读器 · 架构设计说明（定稿 v1.1 · 交付版）

> 一个壳，多种源，三类媒体（漫画 / 小说 / 视频）。协议、运行时、数据模型、媒体管线、分发、验收门的完整定版。
>
> **这份文档就是全部材料**：没有别的附件，接手 AI 读完即可独立开工。本文件是 `docs/spec-final.pdf` 的 Markdown 版，内容一致。

---

## 第 0 章　你收到了什么，现在做什么

### 0.0　一句话

**这份 PDF 就是全部材料。**没有别的附件与补充说明，发给你的人不会再回答提问——该拍板的都已在本文拍完。你的任务不是重新设计，而是照着实现、按表验收、按格式回报。

> **提示**
> **先读这一页，再读正文。**读完全文（三十余页）再动手，不要边读边写。第 3、4、5 章是地基，第 17.2 节是边界。

### 0.1　第一步：把下面这段当作你的任务书

```
你是一个 Flutter 工程师。按本 PDF《源插件阅读器 · 架构设计说明（定稿）》实现一个
Android 优先的壳，能加载并运行按本协议编写的源插件，支持漫画、小说、视频三类媒体。

硬性约束，逐条不许改：
1. 插件协议 v1 冻结：manifest 字段、四个方法签名、返回形状、错误码字符串，按第 4 章
   与附录 A/B/C 写死的来。协议主版本、方法名、错误码只增不改。
2. 技术栈按第 1 章：Flutter 3 / Dart 3、WebView 隐藏实例池 + 原生桥、drift / SQLite、
   Dio、Riverpod。新增第三方依赖须先写进文档再动 pubspec。
3. 壳不认识任何具体站点。所有站点知识只存在于插件里；壳里出现任何站点名、域名、
   HTML 选择器，视为实现错误（第 18.2 节 CI 会拦）。
4. 分发只用静态 index.json + 每包 SHA-256，不建中心服务器，不做账号体系。
5. 第 17.2 节的五条不含项，一个都不实现，也不要「顺手」加回来。

工作方式：
1. 先复述：目标一句话、四层各层职责、四个方法的输入输出、你认为的三个最大风险。
   复述之后直接开工，不要等确认（见 0.6：没人会回复你）。
2. 分阶段做，一次只做一阶段，顺序与判据见 0.3；不要一次做完整 App。
3. 每步先跑测试。四链路全绿才算完成，用本地 fixture 验证，不依赖任何真实站点。
4. 每步代码可单独回滚。回报改了哪些文件、怎么验证、命令与输出贴出来。
5. 文档没写死的地方按 0.6 的默认值规则处理，并登记到「待确认清单」，不要停工等答复。
```

### 0.2　阅读顺序（读完要能回答的问题）

| 读哪 | 读法 | 读完后你应该能回答 |
|---|---|---|
| 第 1–3 章 | 通读 | 为什么是 Flutter + WebView 池 + drift？四层之间谁能调谁？ |
| 第 4–5 章 | 精读，逐字段 | manifest 有哪些字段？四个方法各返回什么？池参数是多少、超时怎么算？ |
| 第 6–8 章 | 精读 | 插件能调哪些桥方法？网络怎么限速重试？三种媒体各自怎么渲染？ |
| 第 9–12 章 | 按需查 | 表结构、页面、Token、扩展点与不可变约定。 |
| 第 13–16 章 | 按需查 | 包格式与索引、工具链四命令、排期与验收表、已知坑。 |
| 第 17–18 章 + 附录 | 开工前读一遍 | 为什么这么定？风险在哪？CI 三条规则是什么？ |

### 0.3　分阶段命令（一次只做一阶段）

| 阶段 | 做什么 | 完成判据（不达标不进下一阶段） |
|---|---|---|
| P1 | 按第 3/4/5 章搭目录、协议模型、RuntimeHost 与 SourceBridge；跑通 mock 源的 feed 第一页与第二页。 | feed 两页数据正确，游标可用，形状校验生效 |
| P2 | 接 search / detail / chapter；三类 mediaKind 各一个 fixture 全绿。 | 4 方法 × 3 媒体 = 12 条用例通过，错误码正确 |
| P3 | 做书架、历史、下载队列、设置页与第 11 章 Token。 | V6–V9 通过 |
| P4 | 做第 13/14 章分发与工具链；跑通 pack + smoke + 离线安装。 | V10–V12 通过 |

### 0.4　每阶段结束，自己回答三问

1. 四链路是不是全绿？哪个用例没过，报什么错误码？
2. 改了哪些文件？有没有动协议、动表结构、动错误码字符串？
3. 怎么验证的？命令和输出是什么？

### 0.5　回报格式（固定三段，禁止「基本完成」）

```
完成项号：V1, V2, V5
未完成项号 + 原因：V3（grep 命中 lib/app/legacy.dart 硬编码域名，待清理）
与本文冲突点：5.2 只实现了硬线，软线未实现；处理方式与预计影响
待确认清单：3 条（见 0.6 规则三）
```

### 0.6　没人回答你时怎么办（默认值规则）

1. **文档写死了**（数值、字段、错误码、形状）→ 照做，不许「优化」。
2. **文档两处冲突** → 取更具体的一处；数值取更保守的一处；仍无法判定按第 3 条处理，并在回报里标红。
3. **文档完全没写** → 选最小可用默认值继续推进，同时在「待确认清单」记一行：位置、你的默认值、为什么这么选、改起来影响多大。**不要停工等答复。**
4. **涉及协议字段、表结构、错误码字符串** → 不许自己发明。选保守方案（不加字段、不改语义），登记后继续，并在回报中单列。

### 0.7　十条不要做（附理由，便于判断边界）

| # | 不要做 | 为什么 |
|---|---|---|
| 1 | 壳里出现站点名、域名、HTML 选择器 | 一条特判就会让「壳不认识站点」失效，后面全靠自觉（第 18.2 节 CI 拦） |
| 2 | 加后端、账号体系、云同步服务 | 一有后端就有内容存储与运营成本，且分发还能静态索引解决 |
| 3 | 改协议主版本、方法名、错误码字符串 | 协议是唯一多方接口，改动等于让所有已装插件失效 |
| 4 | 换技术栈（drift→sqflite、Riverpod→Provider） | 选型是验收基线，换掉等于 V1–V12 全部重测 |
| 5 | 未经文档新增第三方依赖 | 依赖是长期成本，先写进文档才能被评审 |
| 6 | 跳过 fixture 直接联真实站点 | 真实站点不可复现，会把「今天能不能发版」交给别人 |
| 7 | 把真实站点当 CI | CI 必须稳定；站点抖动会让红灯失去意义 |
| 8 | 把缓存当数据源清理进度 / 收藏 / 书签 | 这三类是可重建表之外的事实数据，丢了无法恢复 |
| 9 | 相信插件返回值不做校验 | 形状校验是宿主责任，也是插件作者唯一的调试线索 |
| 10 | 把第 17.2 节的不含项加回来 | 那是本项目的边界声明，不是待办清单 |

### 0.8　开工前自检（勾完再写第一行代码）

| □ | 检查项 |
|---|---|
| □ | 我能用一句话说出这个 App 是什么：一个壳 + 源插件，壳不认识任何站点。 |
| □ | 我能画出四层（UI / Domain / Runtime / Storage）并说出依赖方向。 |
| □ | 我能默写四个方法名，并说出各自返回体的必填字段。 |
| □ | 我知道池上限 6、硬线 350 MB、软线 250 MB、单次调用 30 秒、熔断 5 次/10 分钟。 |
| □ | 我知道错误码只增不改，且 UI 只读 `retryable`，不解析 `message`。 |
| □ | 我知道验收分两层，fixture 阻塞合并、真实源阻塞发布。 |
| □ | 我读过第 17.2 节的五条不含项，并确认不会实现它们。 |
| □ | 我已经建好 `test/fixtures/mock-server` 的三套假数据（漫画 / 小说 / 视频）。 |

> 八项里有一项勾不上，回到对应章节重读，不要开始写代码——返工成本从这里开始指数增长。

## 第 1 章　结论与选型：一句话定版

**结论：干净重写的 Flutter 壳 + 沙箱化 JS 源运行时 + 冻结的源插件协议 v1。壳负责一切通用能力，插件只负责把某个源的数据翻译成协议形状。没有后端，没有账号体系，没有中心服务器。**

### 1.1　技术栈定版

| 层 | 选型 | 理由与不可替换性 |
|---|---|---|
| UI / 框架 | Flutter 3.x（stable）、Dart 3.x | 一套代码覆盖 Android/iOS/桌面；长列表与图片解码性能足够；社区组件成熟。不用 Compose 的原因是要保留 iOS 与桌面路径，避免二次开发。 |
| 状态管理 | Riverpod 2.x | 依赖注入与异步状态一体，便于给测试注入 mock 源。 |
| 源运行时 | Android：系统 WebView 隐藏实例池；桌面/iOS：QuickJS 或 Node 子进程（v1.0 只做 Android） | 插件要 fetch、解析 JSON、偶尔要 DOM 能力；WebView 提供真实浏览器环境与成熟调试手段（chrome://inspect），插件作者上手最快。 |
| 数据库 | drift（SQLite）+ FTS5 | 类型安全、编译期校验 SQL、迁移可控；FTS5 支持中文检索（bigram 分词）。 |
| 网络 | Dio | 拦截器、取消、Range 下载、连接池；插件不直接摸 socket。 |
| 视频 | media_kit（libmpv） | HLS/DASH/ASS 字幕/硬解兼容性明显优于 video_player；v1.0 可先用 video_player 顶，但接口按 media_kit 设计。 |
| 图片 | 自研管线 + flutter_image_compress 兜底 | 需要控制解码尺寸、分片渲染与磁盘缓存，现成组件控制粒度不够。 |

### 1.2　三个「为什么不」

- **为什么不做后端：**后端一出现就有账号、有内容存储、有运营成本，也把「壳不认识站点」这条纪律破坏掉。静态 index.json 足以做分发，同步放用户自己的 WebDAV。
- **为什么不上 QuickJS 做 v1.0：**QuickJS 体积小、启动快，但缺 DOM 与完整 fetch，插件作者要为每个源补 polyfill，出错面更大。等协议稳定、插件数量上来后，再把 QuickJS 作为「轻量源」的可选档位。
- **为什么协议要冻结：**协议是唯一的多方接口。壳可以随时重写，插件不能随时重写——插件是别人（或未来的你）写的。改协议等于让存量插件全部失效。

## 第 2 章　范围：源的类型与明确不含项

### 2.1　什么是「源」

源 = 一份可安装的数据接口描述 + 一小段翻译代码。它对壳承诺四件事：能给列表、能搜索、能给详情、能给某一章的媒体。壳对源承诺四件事：给我运行环境、给我受限网络、给我缓存与存储、给我统一的错误语义。

一个源可以同时支持多类媒体（例如一个自建服务器既放漫画又放小说），用 `mediaKind` 数组声明。壳按媒体类型路由到不同 UI：漫画 → 阅读器，小说 → 排版阅读器，视频 → 播放器。

### 2.2　v1.0 支持的五类源

| 类型 | 典型形态 | 接入方式 |
|---|---|---|
| 本地库 | 手机/平板/SD 卡上的文件 | 内置 `builtin.local` 源：扫描目录，识别 CBZ / ZIP / 图片文件夹 / EPUB / TXT / MP4 / MKV；不联网。 |
| 自建媒体服务器 | NAS 上的 Kavita / Komga / Calibre-Web / Jellyfin | 内置 OPDS 源 + 各服务的适配源；走用户自己的局域网或反代域名，带 Basic/Token 认证。 |
| 授权 API | 你签了授权或自己运营的内容接口 | 按对方的 JSON 接口写插件，manifest 里声明 `hosts` 白名单。 |
| 公开合法内容 | Project Gutenberg、Standard Ebooks、Internet Archive、带 enclosure 的 RSS | 内置若干只读源；这类源通常只有 novel / comic 两类。 |
| 你自己的站点 | 你自己部署的站，接口你自己定 | 标准插件；需要登录时用 `auth.type = cookie` + 壳提供的登录 WebView。 |

### 2.3　明确不含项（越界即改项目）

> **注意**
> **以下能力不属于本项目，任何阶段都不实现，也不要「顺手」加：**
> 1. 针对第三方内容站点的页面采集与站点适配（选择器、反混淆、接口逆向）。
> 2. 绕过访问控制的手段：验证码识别、Cloudflare 类挑战自动过关、请求指纹伪装、代理池轮换、账号池。
> 3. 对受保护媒体文件的解密、去水印、密钥还原（无论算法多简单）。
> 4. 按站点 URL 自动探测并生成插件的「探站」管线。
> 5. 内容转售、分发、聚合索引托管他人作品的功能。

为什么把边界写进架构文档：因为「壳不认识站点」这条纪律和上述能力是互斥的。一旦为了某个站加一个特判，壳就开始腐烂，而且再也说不清自己是什么。把边界写成不可变约定，是为了保护架构本身。

## 第 3 章　总体架构：四层、一条数据流

### 3.1　四层

| 层 | 职责 | 不许做的事 |
|---|---|---|
| 表现层 UI | 页面、组件、Token、动效、手势 | 不直接调网络，不直接读数据库，不认识插件 |
| 领域层 Domain | 用例：拉列表、开详情、进章节、下载、同步、去重 | 不写 SQL 细节，不碰平台 API |
| 源运行时 Runtime | 加载插件、沙箱执行、桥接网络与存储、超时熔断、结果校验 | 不做业务判断，不认识媒体类型语义 |
| 存储层 Storage | drift 数据库、文件缓存、图片缓存、下载目录、密钥 | 不发起网络请求，不做 UI 决策 |

依赖方向严格单向：UI → Domain → Runtime → Storage。反过来只能通过事件：Runtime 抛错误码给 Domain，Domain 转成 UI 状态；Storage 只被上层调用。

### 3.2　一次阅读的完整数据流

```
用户点开一部作品
  └─ UI: WorkDetailPage(sourceId, workId)
      └─ Domain: OpenWorkUseCase
          ├─ Storage: 查 work 缓存（命中且未过期 → 直接出）
          └─ Runtime: invoke(sourceId, "detail", {id})
              ├─ 沙箱拉起/复用实例
              ├─ 插件执行 → 返回 JSON
              ├─ Runtime 校验形状（必填字段、类型、长度上限）
              └─ 失败 → 统一错误码；成功 → 结果回 Domain
          └─ Storage: 写 work / chapters，更新 lastSeenAt
  └─ UI 渲染；用户点某一章
      └─ Domain: OpenChapterUseCase
          └─ Runtime: invoke(sourceId, "chapter", {id})
              ├─ comic → pages[] → ImagePipeline 下载/解码/缓存 → 阅读器
              ├─ novel → text/html → 排版引擎 → 阅读器
              └─ video → streams[] → PlayerController → 播放器
```

> **提示**
> **纪律：**任何页面都不允许出现「如果是某站点就……」。需要站点知识的地方，一定是插件返回值里带的字段（例如 `headers`、`quality`、`decryptHint` 这种通用容器），而不是壳里的 if。

### 3.3　进程与线程模型

- UI 与领域层跑在 Flutter 主 isolate。
- 图片解码、CBZ 解包、文本排版预处理跑独立 isolate；每条任务有大小上限，超过则分片。
- 插件 JS 跑在 WebView 的渲染进程，与主 isolate 通过 MethodChannel 通信；一次调用一个请求 ID，结果用 JSON 字符串回传，禁止传二进制。
- 数据库操作走 drift 的后台 isolate，禁止在主线程做全表扫描。

## 第 4 章　插件协议 v1：manifest 与四个方法

协议只做一件事：把「一个源能提供什么」压成四个函数的输入输出。协议里没有站点、没有选择器、没有页面结构，只有一个源能自证的数据形状。

### 4.1　manifest（source.json）字段表

| 字段 | 必填 | 类型与说明 |
|---|---|---|
| `id` | 是 | 反向域名式唯一标识，如 `io.example.nas`。一旦发布不可更改，数据库、缓存目录、权限记录都以它为主键。 |
| `name` | 是 | 展示名，≤ 40 字符。 |
| `version` | 是 | semver，插件自身版本。 |
| `apiVersion` | 是 | 协议主版本，v1.0 固定为 `1`。宿主支持区间表见 4.5。 |
| `mediaKind` | 是 | 数组，取值 `comic` / `novel` / `video`，可多选。 |
| `entry` | 是 | 入口文件，固定 `main.js`（v1 只允许单文件 + assets）。 |
| `hosts` | 是 | 网络白名单，形如 `["nas.example.lan", "cdn.example.com"]`。桥层只放行这些域，其余请求直接 `E_HOST`。 |
| `capabilities` | 是 | `{feed, search, detail, chapter}` 四个布尔 + 可选的 `auth`、`filters`、`paging`。`false` 的方法宿主不会调用。 |
| `auth` | 否 | `{type: "none"\|"cookie"\|"header"\|"token", loginUrl?, fields?}`。壳据此弹登录页或设置项，不让插件自造账号界面。 |
| `rateLimit` | 否 | `{concurrency: 4, minIntervalMs: 150}`，默认值就是壳的礼貌限速；插件只能调低不能调高。 |
| `cache` | 否 | `{feedTtlSec: 600, detailTtlSec: 3600}`，告诉壳缓存多久算新鲜。 |
| `permissions` | 否 | 向用户展示的能力清单，用于安装确认页：`["net", "store", "clipboard"]`。 |
| `minHostVersion` | 否 | 低于此宿主版本拒绝安装，避免协议细节差异导致的隐性 bug。 |

### 4.2　四个方法（签名冻结）

插件在 `main.js` 里注册：`Source.register({ feed, search, detail, chapter })`。宿主调用方式为 `invoke(id, method, params)`，参数与返回值一律纯 JSON，禁止函数、Date、二进制。单次调用参数 ≤ 64 KB，返回体 ≤ 2 MB（超出报 `E_LIMIT`，请分页）。

| 方法 | 入参 | 返回 |
|---|---|---|
| `feed` | `{page:number, filter?:object}` | `{items: Work[], next?: string}`，`next` 为不透明游标，宿主原样回传，不得解析。 |
| `search` | `{query:string, page:number, filter?:object}` | 同 feed。 |
| `detail` | `{id:string}` | `{work: Work, chapters: Chapter[]}`，chapters 按正序，最多 5000 条，超出分页由 `detail` 的 `page` 扩展字段处理（v1.1 预留）。 |
| `chapter` | `{id:string}` | 按 `mediaKind` 返回三种载荷之一，见 4.3。 |

#### 4.2.1　Work / Chapter 形状

```
Work {
  id:       string      // 源内唯一，稳定不变
  title:    string      // ≤ 200
  cover:    string?     // 绝对 URL 或此前的 assets 相对路径
  author:   string?
  tags:     string[]    // ≤ 20
  summary:  string?     // ≤ 2000
  latest:   string?     // 最新章节展示用
  mediaKind: "comic"|"novel"|"video"
  extra:    object?     // 源自定义，壳原样存、原样回传
}

Chapter {
  id:     string
  title:  string
  index:  number        // 从 1 开始，用于跨源对齐进度
  group:  string?       // 卷/季
  count:  number?       // 页数或时长（秒），可空
}
```

### 4.3　三种媒体载荷

```
// comic
{ kind: "comic",
  pages: [ { url: string, headers?: object, width?: number, height?: number } ] }

// novel
{ kind: "novel",
  format: "text" | "html",
  content: string,           // ≤ 512 KB，超出请拆章
  title?: string }

// video
{ kind: "video",
  streams: [ { url: string, type: "hls"|"dash"|"mp4",
               quality?: string, headers?: object, subtitles?: [{url,lang}] } ],
  durationSec?: number,
  poster?: string }
```

**约定：**壳不理解 `url` 背后是什么，只按 `type` 选播放器或图片管线；`headers` 原样附加（例如自建服务器需要的 Referer / Token）；壳不做任何内容转换与解密，拿到什么放什么。

### 4.4　统一错误码（字符串冻结，只增不改）

| 错误码 | 含义 | 壳的行为 |
|---|---|---|
| `E_NETWORK` | 连接失败 / DNS / TLS | 提示重试，计入失败计数 |
| `E_TIMEOUT` | 超过 30 s | 回收实例，提示超时 |
| `E_BLOCKED` | 403/429 或源明确拒绝 | 尊重 Retry-After，退避后重试一次，仍失败标红 |
| `E_AUTH` | 未登录或凭证过期 | 跳登录流程，不清缓存 |
| `E_NOTFOUND` | 作品/章节不存在 | 展示空态，不重试 |
| `E_PARSE` | 返回形状不合法 | 标「源异常」，附首个不合法字段路径 |
| `E_LIMIT` | 超体积/超条数 | 提示分页，不截断 |
| `E_HOST` | 请求不在 hosts 白名单 | 拒绝请求并记录，安装页提前警告 |
| `E_UNSUPPORTED` | 方法未实现 | UI 隐藏对应入口 |
| `E_INTERNAL` | 插件自身异常 | 抓栈到日志，熔断计数 +1 |

错误对象固定形状：`{code, sourceKey, method, message, retryable}`。`retryable` 由壳按错误码判定并写入，UI 只读这个布尔值决定要不要显示「重试」，**不解析 message**；`message` 给用户看（≤ 120 字，人话），`method` 与 `sourceKey` 供日志定位。插件抛错时只需给 `code` 与 `message`，其余由壳补齐。

### 4.5　版本协商

- 宿主维护 `supportedApiVersions = [1, 2]` 这样的区间表；插件 `apiVersion` 不在表内 → 安装页警告并禁用。
- v1 内新增可选字段不算破坏性变更；删除字段、改变语义 = 升 `apiVersion`。
- `minHostVersion` 用于反向约束：插件依赖某个桥 API 时先写这个字段。
- 宿主对未知字段一律忽略并原样透传（前向兼容），不得因未知字段报错。

## 第 5 章　源运行时：沙箱选型与参数

### 5.1　三种运行时对比（结论：WebView 池）

| 方案 | 启动 | 内存/实例 | 能力覆盖 | 定版 |
|---|---|---|---|---|
| WebView 隐藏实例池 | 200–400 ms | 25–60 MB | 真实 fetch / Cookie / DOM / 调试工具，插件作者最熟 | 采用 |
| QuickJS / JSCore | < 30 ms | 2–8 MB | 无 DOM，fetch 要自补，插件写法受限 | v1.1 备选 |
| Node 子进程 | 300 ms+ | 40 MB+ | 能力最强，但 Android 上要打包运行时，体积与崩溃率不划算 | 桌面端可用 |

### 5.2　池参数（写死）

| 参数 | 值 | 说明 |
|---|---|---|
| 同时存活实例 | ≤ 6 | 聚合搜索要并发跑多源，上限 6；超过按 LRU 回收最久未用，回收前先落盘 Cookie 罐与 `store`。 |
| 启动方式 | 懒启动 | 首次 invoke 时创建；加载完成前的同源调用排队，不并发创建。 |
| 空闲回收 | 5 min | 销毁 WebView 与 JS 堆；本地状态不丢。 |
| 单次调用超时 | 30 s | 超时即回收该实例，返回 `E_TIMEOUT`。 |
| 熔断 | 5 分钟内 5 次失败 | 熔断 10 分钟，源管理页标红，UI 提示「该源暂不可用」。 |
| 池内存硬线 | 350 MB | 安全阀：触线立即回收 LRU 且不再新开实例，宁可排队不可崩。 |
| 池内存软线 | 250 MB | 性能阀：触线只提前回收**空闲**实例，不阻塞新调用。 |
| 单次返回体 | 2 MB / 64 KB 入参 | 超出 `E_LIMIT`。 |

### 5.3　实例隔离

- **存储隔离：**每个插件独立 `store` 命名空间（KV，上限 1 MB），独立 Cookie 罐目录 `cookies//`。
- **网络隔离：**桥层按 `hosts` 白名单逐个校验请求，不在表内直接 `E_HOST`。
- **文件隔离：**插件无文件系统访问；缓存目录由宿主按 `sourceId` 分配，插件拿不到路径，只能拿句柄式 URL。
- **生命周期：**卸载插件时删除其 Cookie、store、缓存与统计，不留残余。

### 5.4　宿主侧的调用骨架

```
Future<Map<String, dynamic>> invoke(String sourceId, String method, Map params) async {
  final src = await registry.get(sourceId);
  if (src == null) throw ParkError('E_NOTFOUND', 'source not installed');
  if (breaker.isOpen(sourceId)) throw ParkError('E_BLOCKED', 'source circuit open');
  final inst = await pool.acquire(sourceId);          // 懒启动 + LRU
  final rid  = nextRequestId();
  try {
    final raw = await inst.eval('__invoke(${jsonEncode(method)}, ${jsonEncode(params)}, "$rid")')
                         .timeout(const Duration(seconds: 30));
    final obj = jsonDecode(raw) as Map<String, dynamic>;
    if (obj['error'] != null) throw ParkError.from(obj['error']);
    final data = obj['data'] as Map<String, dynamic>;
    Schema.validate(method, src.mediaKind, data);      // 形状校验，失败 E_PARSE
    breaker.success(sourceId);
    return data;
  } catch (e) {
    breaker.fail(sourceId, e);
    rethrow;
  }
}
```

> **提示**
> **要点：**形状校验放在宿主侧，不信任插件自检。校验失败要报出「哪个字段、期望什么、实际什么」，这是插件作者唯一的调试线索。

## 第 6 章　桥 API 白名单：能力与禁止项

桥（`SourceBridge`）是插件唯一能看到的世界。白名单之外的一切都不存在：没有 `require`、没有文件系统、没有 `eval` 外部代码、没有 socket、没有进程信息。

| API | 签名 | 说明 |
|---|---|---|
| `bridge.fetch` | `({url, method?, headers?, body?, timeoutMs?})` | 仅 http/https，仅 `hosts` 白名单；返回 `{status, headers, text}`；自动带该源 Cookie 罐；不做 UA 伪装。 |
| `bridge.store` | `get(key) / set(key, value) / remove(key)` | 每源 1 MB；值必须是 JSON 可序列化。 |
| `bridge.crypto` | `digest(algo, text) / hmac(algo, key, text)` | 用于接口签名（如自建服务的时间戳签名），不提供对称/非对称解密。 |
| `bridge.log` | `write(level, msg)` | 进入源日志环形缓冲（最近 200 条），设置页可导出。 |
| `bridge.auth` | `openLogin(url) / status()` | 打开壳提供的登录 WebView，成功后 Cookie 自动进罐。 |
| `bridge.now` | `()` | 毫秒时间戳，供接口签名用。 |

### 6.1　明确不提供的

- 任意域请求（白名单外一律 `E_HOST`）、原始 socket、WebSocket 直连。
- 文件读写、路径枚举、安装其他插件、修改 manifest。
- 读取壳的数据库、其他源的 Cookie 或 store。
- 动态执行下载来的 JS（`eval`/`new Function` 对远程内容）；这条同时是安全与可审计性要求。

> 桥方法只增不改。新增必须写进本文档与附录 B，并抬 `minHostVersion`。

## 第 7 章　网络层：通道、限速、重试与缓存

### 7.1　通道

v1.0 只有一条通道：**原生 HTTP（Dio）**。插件通过 `bridge.fetch` 发请求，宿主统一加超时、限速、重试、日志与 Cookie。WebView 通道仅用于 `bridge.auth` 的登录流程（需要走真实页面与 JS），不用于数据请求。

> **提示**
> 为什么不给插件「WebView 抓数据」的通道：那会把壳变成浏览器自动化工具，插件里必然出现 DOM 选择器与等待逻辑，架构立刻退化。数据请求留在 JSON 层，可校验、可缓存、可审计。

### 7.2　限速与重试（礼貌客户端）

| 规则 | 值 | 说明 |
|---|---|---|
| 同域并发 | ≤ 4 | 超出排队，不丢弃。 |
| 最小间隔 | 150 ms | 同域请求串行间隔下限；插件只能调大。 |
| 429 / 503 | 读 Retry-After | 按响应头等待；没有头则指数退避 1s → 3s → 9s，最多 3 次。 |
| 5xx | 重试 1 次 | 间隔 1 s，仍失败报 `E_NETWORK`。 |
| 单请求超时 | 15 s | 整体调用 30 s 的上限之内。 |
| 域名切换 | 连续 3 次失败 | 按 manifest `hosts` 顺序尝试下一个，成功后写本地偏好的「当前域」，不改插件文件。 |

### 7.3　缓存分层

- **L1 元数据：**drift 表，按 `cache.feedTtlSec / detailTtlSec` 判新鲜；命中直接返回，不发请求。
- **L2 图片/媒体：**磁盘 LRU，默认上限 2 GB（设置页可调），条目带 `etag/lastModified` 做条件请求。
- **L3 下载：**用户显式下载的内容，永不自动清理。
- **离线优先：**断网时 feed/detail 读缓存并标注「离线数据 · 更新于 X」，不弹错误。

## 第 8 章　媒体管线：漫画 / 小说 / 视频

### 8.1　漫画

1. **下载：**按页并发 4，单页失败重试 2 次（间隔 1 s / 3 s），保留 `headers`。
2. **校验：**魔数判断 JPEG / PNG / WebP / AVIF；不是图片直接丢弃并记 `E_PARSE`，不写缓存。
3. **解码：**在 isolate 内 `instantiateImageCodec(targetWidth)`，解码后内存上限 80 MB/张；超长图按 4000 px 纵向切片渲染。
4. **显示：**纵向连续滚动为唯一默认模式；双击缩放 2x；左右滑动切章；顶部悬浮进度条显示页号。
5. **预加载：**当前章 ±2 页；进入下一章时预取第一页；相邻章仅在 Wi-Fi 下预取 2 页。
6. **缓存：**按 `sourceId/workId/chapterId/page` 落盘，LRU 2 GB，命中即秒开。
7. **智能裁白边：**默认开，阈值 0.92 亮度、连续 3% 边宽才裁；设置可关。
8. **导出：**已下载章节导出 CBZ（原图打包不转码），文件名 `作品名 - 章节名.cbz`。

### 8.2　小说

- **输入：**`format: text | html`。`html` 走白名单标签清洗（p/br/h1-h3/strong/em/blockquote/img），其余标签剥掉，脚本一律丢。
- **排版：**自绘 `ChapterText`：字号 14–26、行距 1.4–2.0、段距 0.6em、首行缩进可选、页边距三档、字体可换（系统字体列表）。
- **分页：**`LayoutBuilder` 缓存分页结果，按章节 + 排版参数做 key；改字号只重排当前章。
- **翻页：**仿真翻页（默认）/ 上下滚动 / 无动画，三选一；翻页动效 280 ms，`Curves.easeOutCubic`。
- **辅助：**目录抽屉、书签、批注（本地）、TTS 朗读（系统引擎，按段落排队）。
- **进度：**记录 `chapterId + charOffset`，跨设备同步只同步这两个值。

### 8.3　视频

| 能力 | 规格 |
|---|---|
| 播放核心 | media_kit（libmpv）；HLS / DASH / MP4 自动识别，硬解优先，软解兜底 |
| 手势 | 左右 10 s 快进/快退、上下调亮度/音量、双击暂停、长按 2x |
| 进度 | 按秒落库；退出后 `resumeAt` 续播；播完标记已看 |
| 预载 | 进度到 5% 预载下一集；单集 < 15 min 整集缓存；最多 6 个预载槽，带过期时间 |
| 字幕 | 外挂 srt / vtt / ass；字号、颜色、底部偏移可调 |
| 后台 | 息屏与后台音频续播；通知栏媒体控制（播放/暂停/下一集） |
| 画质 | 按 `streams[].quality` 列出，默认选「自适应」或最高可用 |

> **提示**
> **接口先行：**v1.0 若先用 video_player 落地，媒体层必须只暴露 `PlayerController` 的抽象（play/pause/seek/setQuality/setSubtitle），换 media_kit 时不改调用方。

## 第 9 章　数据模型：drift 表结构与迁移

### 9.1　表清单

| 表 | 作用 | 关键索引 |
|---|---|---|
| `sources` | 已安装源：id、name、version、apiVersion、mediaKind、enabled、stats | PK(id) |
| `works` | 作品：sourceId、remoteId、title、author、cover、summary、mediaKind、updatedAt | UK(sourceId, remoteId)；idx(title) |
| `work_alias` | 跨源同一作品的归并：canonicalId、sourceId、workId、score | idx(canonicalId) |
| `chapters` | 章节：workId、remoteId、index、title、count | UK(workId, remoteId) |
| `progress` | 进度：workId、chapterId、charOffset / page / positionSec、updatedAt | PK(workId) |
| `favorites` | 收藏：workId、groupId、createdAt | PK(workId) |
| `downloads` | 下载任务：id、workId、chapterId、state、bytes、path、error | idx(state) |
| `history` | 浏览历史：workId、lastAt | idx(lastAt) |
| `kv` | 设置、源 store、同步元数据 | PK(ns, key) |
| `works_fts` | FTS5 全文索引（title、author、tags） | virtual table |

### 9.2　DDL 摘要

```
CREATE TABLE works (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  source_id   TEXT NOT NULL,
  remote_id   TEXT NOT NULL,
  title       TEXT NOT NULL,
  author      TEXT,
  cover       TEXT,
  summary     TEXT,
  media_kind  TEXT NOT NULL CHECK (media_kind IN ('comic','novel','video')),
  extra       TEXT,
  updated_at  INTEGER NOT NULL,
  UNIQUE (source_id, remote_id)
);
CREATE INDEX idx_works_title ON works(title);

CREATE VIRTUAL TABLE works_fts USING fts5(
  title, author, tags,
  content='', tokenize='unicode61'   -- 中文再叠一层 bigram 预处理
);
```

### 9.3　迁移策略

- `schemaVersion` 单调递增；每次升级写一个 `Migration`，只做加法（加表、加可空列）。
- 破坏性变更必须先写进本文档，并在迁移里做「备份 → 转换 → 校验行数」三步。
- 用户可见的备份 JSON 格式在 v1.0 冻结：`{version, exportedAt, sources[], favorites[], progress[], settings{}}`，v1.1 的 WebDAV 同步只推拉这一个文件。
- 大数据表（works、chapters）允许重建；进度、收藏、书签绝不允许丢。

## 第 10 章　页面清单与交互规格

v1.0 共 10 页，不多不少。新增页面须先改本文档。

| # | 页面 | 要点 |
|---|---|---|
| 1 | 发现 | 按已启用源分栏；每源一行「最新」横滑卡片（≤ 20 条）+ 「更多」入口；下拉刷新单源或全部；空源提示「去装源」。 |
| 2 | 搜索 | 聚合搜索：并发调用所有启用源的 search，单源 8 s 超时，先回先显并标注「N 个源仍在搜索」；结果按源分组，可切「合并视图」（见 12 章 E5）。 |
| 3 | 详情 | 封面、标题、作者、标签、简介（折叠 4 行）、章节列表（正序/倒序切换）、「开始阅读 / 继续阅读」主按钮、收藏、下载全部。 |
| 4 | 漫画阅读器 | 纵向连续；顶部/底部栏点击呼出；页号、章节切换、亮度、裁白边开关。 |
| 5 | 小说阅读器 | 三档翻页、字号行距面板、目录/书签/批注抽屉、TTS 控制条。 |
| 6 | 视频播放器 | 全屏手势层、画质菜单、字幕菜单、倍速、下一集、投屏预留入口（v1.1）。 |
| 7 | 书架 | 收藏 + 最近阅读两个 Tab；网格/列表切换；长按多选（移动分组、删除、导出）。 |
| 8 | 下载 | 进行中 / 已完成 / 失败三段；暂停、重试、导出 CBZ、清理。 |
| 9 | 源管理 | 已安装列表（状态灯：正常/异常/熔断）、启用开关、排序、卸载、更新；从文件安装；添加索引地址；源日志入口。 |
| 10 | 设置 | 外观（主题/字号/密度）、阅读（默认翻页/裁白边）、网络（并发/缓存上限/仅 Wi-Fi 下载）、存储（清理缓存）、备份与恢复、关于。 |

## 第 11 章　视觉 Token 与动效

### 11.1　Token 表（组件内禁止魔法数）

| 类别 | 值 |
|---|---|
| 间距 | 4 / 8 / 12 / 16 / 24 / 32（8pt 网格） |
| 圆角 | 卡片 12、按钮 10、封面 8、面板 16 |
| 字号 | 11 辅助 / 13 正文小 / 15 正文 / 17 标题 / 22 大标题 / 30 封面标题 |
| 行高 | 正文 1.5；阅读器 1.7–1.9 可调 |
| 颜色 | 由 `ColorScheme.fromSeed` 派生；深色默认；强调色 6 套预设（靛青/黛青/苔绿/绛紫/琥珀/石墨） |
| 层级 | 背景 / 表面 / 表面+1 / 描边；阴影只用于浮层，卡片用描边不用阴影 |
| 动效 | 页面切换 220 ms `easeOutCubic`；列表进入 180 ms 淡入 + 上移 8 dp；骨架屏 shimmer 1.2 s 循环 |

### 11.2　状态规范

- **加载：**骨架屏优先于转圈；超过 400 ms 才显示骨架，避免闪烁。
- **空态：**一句话说明 + 一个动作按钮（「去装源」「换个关键词」）。
- **错误：**错误码不直接暴露；显示人话 + 「重试」，日志里保留错误码。
- **离线：**顶部细条「离线模式 · 显示缓存」，不打断阅读。

## 第 12 章　扩展点与不可变约定

### 12.1　七个扩展点（清单封闭）

| # | 扩展点 | 用途与验收方式 |
|---|---|---|
| E1 | SourceRuntime | 新增运行时后端（QuickJS、桌面子进程）。验收：同一 fixture 插件在两种后端下返回一致。 |
| E2 | MediaPipeline | 新增媒体类型（音频、PDF）。验收：新增一种 kind 的全链路用例通过。 |
| E3 | ReaderPlugin | 阅读器模式扩展（横向分页、双页）。验收：切换模式不丢进度。 |
| E4 | ThemePack | 主题包：色板 + 字体 + 圆角。验收：导入后全局一致，无硬编码色残留。 |
| E5 | MergeService | 跨源去重：标题归一化（去标点、繁简统一）+ 作者联合键 → canonicalId，写 `work_alias`。验收：至少 2 个源共有的作品出 1 条合并条目。 |
| E6 | SyncProvider | 备份同步：v1.0 定格式，v1.1 接 WebDAV。验收：两台设备来回同步，收藏取并集、进度取 new。 |
| E7 | ExportFormat | 导出格式：CBZ / EPUB / 纯文本 / 备份 JSON。验收：导出文件可被第三方工具打开。 |

### 12.2　不可变约定（违反即回滚该变更）

1. 协议主版本、四个方法名、错误码字符串、返回形状的必填字段。
2. 「壳不认识站点」：壳代码里不得出现任何具体域名、站点名、页面结构假设。
3. 依赖方向：UI → Domain → Runtime → Storage，不允许反向引用。
4. 桥 API 只增不改，新增须先进文档。
5. 数据表主键与唯一键；进度/收藏/书签的任何迁移都必须可回读。
6. 分发格式：插件包 = zip + `source.json` + `main.js` + `assets/`，索引 = `index.json` + sha256。
7. 不含项（第 2.3 节五条）不在任何阶段实现。

## 第 13 章　插件分发：包格式、索引、版本

### 13.1　包结构

```
my-source-1.2.0.zip
├── source.json        # manifest，必须在根
├── main.js            # 入口，必须在根
├── assets/
│   └── icon.png       # ≤ 256×256
└── README.md          # 可选，安装页展示
```

安装流程：校验 zip 结构 → 读 manifest → 校验 `apiVersion` 与 `minHostVersion` → 校验 `entry` 存在 → 计算包 sha256 与索引比对（若来自索引）→ 展示权限确认页 → 写入 `/sources//` → 注册。

### 13.2　索引（index.json）

```
{
  "schema": 1,
  "updatedAt": "2026-12-14T00:00:00Z",
  "sources": [
    { "id": "io.example.nas", "name": "我的 NAS",
      "version": "1.2.0", "apiVersion": 1,
      "mediaKind": ["comic","novel"],
      "url": "https://cdn.example.com/plugins/io.example.nas-1.2.0.zip",
      "sha256": "…64 hex…",
      "size": 18234,
      "minHostVersion": "1.0.0" }
  ]
}
```

- 索引可放任意静态托管（GitHub Pages、jsDelivr、对象存储），不需要服务端。
- 支持多索引：用户可添加自定义索引地址，本地合并去重，同 id 取版本高者。
- 更新：比对 semver；下载 → 校验 sha256 → 原子替换目录（先写 `.tmp` 再 rename）→ 保留上一版用于回滚。
- 失败回滚：新版本连续 3 次四链路失败，自动回滚上一版并标红提示。

## 第 14 章　工具链：模板、lint、smoke 四链路

工具链是 `srcli`（Dart CLI，随仓库一起分发），只做四件事。它不联网探测真实站点，全部基于本地 fixture。

| 命令 | 作用 |
|---|---|
| `srcli new ` | 生成插件骨架：source.json 模板、main.js 四个空实现、assets 目录、README。 |
| `srcli lint ` | 静态检查：manifest 必填字段、id 格式、hosts 合法性、main.js 是否注册四方法、是否使用禁用 API（eval/Function/XMLHttpRequest）。 |
| `srcli pack ` | 打 zip、生成 sha256、输出可直接粘进 index.json 的条目。 |
| `srcli smoke ` | 对本地 fixture 服务器跑四链路 × 各 mediaKind，逐条断言字段与错误码，输出通过表。 |

### 14.1　fixture 服务器

仓库内置 `fixtures/mock-server`：一个本地 HTTP 服务，提供 comic / novel / video 三套假数据（列表分页、搜索、详情、章节、图片、m3u8），并支持注入故障：`?fail=403`、`?delay=35000`、`?badjson=1`、`?oversize=1`。smoke 用它验证 `E_BLOCKED / E_TIMEOUT / E_PARSE / E_LIMIT` 四条错误路径。

> **提示**
> **验收口径：**四链路 = feed / search / detail / chapter；三媒体 = comic / novel / video。全绿定义：12 条主路径 + 4 条错误路径全部断言通过，且耗时在阈值内（feed < 800 ms，detail < 1.2 s，chapter < 1.5 s，均为本地 fixture 口径）。

## 第 15 章　排期与验收表

### 15.1　六周单人排期

| 周 | 交付物 | 可验证结果 |
|---|---|---|
| W1 | 工程骨架、协议模型、drift 表、RuntimeHost、桥白名单 | mock 源 feed 两页通过 |
| W2 | 四方法 + 三媒体载荷、错误码映射、熔断与限速 | 12 条主路径全绿 |
| W3 | 漫画阅读器 + 图片管线 + 缓存；小说排版引擎 | 连读 50 章无 OOM，翻页 < 120 ms |
| W4 | 视频播放器 + 下载队列 + 书架/历史 | 断点续播、CBZ 导出正确 |
| W5 | 源管理、索引安装、更新与回滚、设置页、Token 全量落地 | 离线安装 + 3 次失败自动回滚 |
| W6 | smoke 工具链、性能加固、崩溃与内存回归、发布包 | V1–V12 全过 |

### 15.2　验收表（全过才发布）

验收分两层，任何一层红都不许发版，但两层的性质不同：**A 层（fixture）**证明壳的形状校验与错误路径，必须 100% 可复现，每次 PR 必跑，失败阻塞合并；**B 层（真实源）**证明源的知识仍然有效，允许抖动与重跑，失败只阻塞「声称发布」，并在发布说明里记明哪个源、什么错误码、重跑几次。fixture 全绿不能替代真实源实测，真实源实测也不能替代 fixture——两者测的是不同责任。

| 编号 | 判定项 | 判定方法 |
|---|---|---|
| V1 | 四方法 × 三媒体 12 条主路径全绿 | srcli smoke 输出 |
| V2 | 四条错误路径（403/超时/坏 JSON/超限）错误码正确 | smoke 故障注入 |
| V3 | 壳代码零站点知识 | grep 域名与站点名，命中即失败 |
| V4 | 桥白名单外请求一律 E_HOST | 单测 |
| V5 | 池上限 6、软线 250 MB 提前回收、硬线 350 MB 阻塞新实例、空闲 5 min 回收、熔断 10 min 生效 | 长跑脚本日志 |
| V6 | 漫画连读 50 章，峰值内存 < 350 MB | Android Profiler |
| V7 | 小说三档翻页、字号切换后进度不丢 | 手动 + 进度断言 |
| V8 | 视频断点续播误差 < 1 s | 用例 |
| V9 | 下载中断后可续传，CBZ 可被第三方打开 | 断网重连 + 解压校验 |
| V10 | 离线安装、更新、回滚全链路 | 手工 + 脚本 |
| V11 | 备份导出/导入后进度、收藏、书签完全一致 | diff |
| V12 | 冷启动 < 1.5 s，页面切换无掉帧（< 1% jank） | Timeline |

## 第 16 章　已知坑与边界条件

| 坑 | 现象 | 对策 |
|---|---|---|
| WebView 内存 | 多源并发后 OOM | 池上限 4 + 250 MB 红线 + 空闲 5 min 回收；大返回体走分页 |
| 超长图 | 单张 30000 px 长图解码崩溃 | 按 4000 px 切片；解码目标宽 = 屏幕宽 × 2 |
| FTS5 中文 | 搜不到中文词 | unicode61 + 写入前 bigram 切分，查询同样切分 |
| 32 位机型 | WebView 进程崩溃率高 | arm64 优先分发；32 位降级为单实例串行 |
| Doze / 后台 | 下载被系统掐断 | 前台服务 + 断点续传；任务状态落库可恢复 |
| SAF 权限 | Android 11+ 无法直接写 SD 卡 | 导出走 SAF 目录授权，内部缓存不依赖外部存储 |
| Cookie 同步 | 登录后数据请求仍 401 | 登录 WebView 与 HTTP 通道共用同一 Cookie 罐，登录成功回调后强制刷新 |
| 时区/时间戳 | 签名接口报过期 | 用 `bridge.now()` 取宿主时间，禁止 `new Date()` |
| 插件更新丢数据 | 换版本后 store 清空 | 按 `id` 保留 store 与 Cookie，更新只替换代码目录 |
| 多源同作品 | 书架重复条目 | E5 归并 + 详情页「其他来源」；未归并时按 sourceId 分组显示 |

## 第 17 章　决策日志：取舍与放弃的方案

> 本章不是论证，是登记。每个决策都写明「选了什么、放弃了什么、判据是什么」，供后续评审与回滚时查。

### 17.1　关键取舍

| # | 决策 | 放弃的方案 | 判据 |
|---|---|---|---|
| D1 | 协议自持、版本单线演进 | 兼容既有插件生态 | 兼容会把历史隐患（字段歧义、隐式行为、源特有错误码）写进新壳；协议是多方接口，越兼容越难收敛。 |
| D2 | WebView 池 6 / 硬线 350 MB / 软线 250 MB | 4 实例 / 250 MB 单线 | 聚合搜索要并发多源，4 个会让慢源排队拖垮整体；软线兼顾可行性与安全。 |
| D3 | 数据只走原生 HTTP | 浏览器通道抓数据 | 浏览器通道会让插件写法从 JSON 退化为 DOM 选择器 + 等待，30 s 预算必被击穿，且 CI 不可测。登录仍用 WebView，但只走 auth。 |
| D4 | 壳不做媒体转换 | 壳内解密 / 转码 | 每加一种算法就要发一次壳版本；转换属于内容侧能力，不该在壳里。 |
| D5 | 工具链只做生成骨架 + 校验 | 按 URL 自动生成插件 | 自动生成的代码无法审计，等于把没人读过的代码装进用户设备。 |
| D6 | 验收两层（fixture / 真实源） | 只用 fixture | fixture 证明不了源的知识有效性；但真实源不可复现，不能当 CI。 |
| D7 | 单入口 `main.js` + assets | 目录式插件 | 包结构固定才能做哈希、原子替换与回滚，也避免插件间隐式依赖。 |
| D8 | FTS5 + bigram 中文切分 | LIKE 模糊查 | 中文不分词时 FTS5 等于没有；后补要重建表并回填，成本十倍。 |
| D9 | 10 页信息架构 | 8 页合并 | 三媒体不可能共用一套阅读界面：小说要排版分页，视频要手势与预载。 |
| D10 | 同步只含收藏 / 进度 / 书签 | 连源配置与凭证一起同步 | 同步个人数据是便利，同步凭证是风险；备份格式里直接不含 Cookie 字段。 |
| D11 | v1.0 只做 Android + 漫画闭环 | 三端三媒体一起上 | 先证明闭环可测，再扩端与媒体类型；每扩一类都走 E1/E2 扩展点，漫画链路零改动。 |
| D12 | 静态索引 + SHA-256 分发 | 中心服务器 + 账号 | 后端一出现就有账号、内容存储与运营成本，并且破坏「壳不认识站点」。 |

### 17.2　明确不含项（任何阶段都不实现）

> **注意**
> 1. 针对第三方站点的页面采集与站点适配（选择器、反混淆、接口逆向）。
> 2. 绕过访问控制：验证码识别、挑战页自动过关、指纹伪装、代理池、账号池。
> 3. 对受保护媒体文件的解密、去水印、密钥还原。
> 4. 按 URL 自动探测并生成插件。
> 5. 内容转售、聚合索引托管他人作品。

## 第 18 章　风险登记与工程门禁

### 18.1　风险登记（建议原样贴进仓库 README）

| # | 风险 | 触发信号 | 缓解 |
|---|---|---|---|
| R1 | 验收依赖外部源，随时可能发不了版 | B 层连续两次因源失败 | 记录失败源清单，允许「带已知问题发布」，不阻塞发版本身 |
| R2 | 源特有错误码持续增加，壳开始认识站点 | 错误码表里源特有码 > 3 个 | 触发架构复审，考虑把该逻辑移出壳 |
| R3 | 池内存在中低端机型破线 | V6 峰值接近 350 MB | 软线提前回收；32 位机型降级为单实例串行 |
| R4 | 插件自动生成且未经审计 | 索引里出现未 lint 的包 | 工具链门禁强制；索引合并前 CI 复核 |
| R5 | 长图 / 大图解码 OOM | 连读 20 章后崩溃率上升 | 4000 px 切片 + 解码宽度上限 + 单图 80 MB 红线 |
| R6 | 迁移丢进度 | 升级后进度为空 | 迁移只做加法；升级前自动备份并在启动时校验行数 |
| R7 | 后台下载被系统掐断 | 下载失败集中在息屏后 | 前台服务 + 断点续传 + 状态落库 |
| R8 | 协议被临时需求撕开 | 出现「只为一个源」的特判 | CI 规则拦截 + 每次改动登记到 17.1 |

### 18.2　三条 CI 规则（建议直接写进流水线）

1. **壳仓库禁止出现具体域名与站点名**（配置文件与测试 fixture 除外）。命中即失败。
2. **壳仓库禁止出现 HTML 选择器字符串**（`querySelector`、`div.`、`XPath` 等）。命中即失败。
3. **错误码必须来自冻结表**；新增码先改文档再改代码，CI 校验错误码字符串集合。

### 18.3　发布前 checklist

1. A 层 fixture 四链路 + 四条故障注入全绿。
2. B 层真实源四链路结果表已附在发布说明里（含失败源与错码）。
3. V1–V12 逐项打勾，未过项写明原因与计划。
4. 备份 JSON 导出/导入 diff 为空。
5. 冷启动与连读性能数据（V6、V12）已记录。
6. 本次改动是否新增错误码、是否动表结构、是否需要迁移——三项都在发布说明里回答。

## 附录

### A　manifest 全量示例

```
{
  "id": "io.example.nas",
  "name": "我的 NAS 库",
  "version": "1.2.0",
  "apiVersion": 1,
  "mediaKind": ["comic", "novel", "video"],
  "entry": "main.js",
  "hosts": ["nas.example.lan", "cdn.example.lan"],
  "capabilities": {
    "feed": true, "search": true, "detail": true, "chapter": true,
    "auth": { "type": "token", "fields": [{ "key": "token", "label": "访问令牌", "secret": true }] },
    "paging": { "style": "cursor" }
  },
  "rateLimit": { "concurrency": 2, "minIntervalMs": 200 },
  "cache": { "feedTtlSec": 600, "detailTtlSec": 3600 },
  "permissions": ["net", "store"],
  "minHostVersion": "1.0.0"
}
```

### B　方法返回 Schema（节选）

```
Work      = { id:string!, title:string!, cover:string?, author:string?,
              tags:[string], summary:string?, latest:string?,
              mediaKind:"comic"|"novel"|"video"!, extra:object? }
Chapter   = { id:string!, title:string!, index:int!, group:string?, count:int? }
FeedPage  = { items:[Work]!, next:string? }
ChapterComic = { kind:"comic", pages:[{url:string!, headers:object?, width:int?, height:int?}]! }
ChapterNovel = { kind:"novel", format:"text"|"html"!, content:string!, title:string? }
ChapterVideo = { kind:"video", streams:[{url:string!, type:"hls"|"dash"|"mp4",
                 quality:string?, headers:object?, subtitles:[{url:string!, lang:string!}]}]!,
                 durationSec:int?, poster:string? }
```

### C　错误码总表

> E_NETWORK · E_TIMEOUT · E_BLOCKED · E_AUTH · E_NOTFOUND · E_PARSE · E_LIMIT · E_HOST · E_UNSUPPORTED · E_INTERNAL（语义见 4.4，字符串冻结）

### D　目录结构

```
lib/
├── app/                 # 入口、路由、主题装配
├── ui/                  # 页面与组件（pages/、widgets/、tokens/）
├── domain/              # 用例、实体、仓库接口
├── runtime/             # 池、桥、schema 校验、熔断、日志
├── media/               # 图片管线、排版引擎、播放器抽象
├── data/                # drift 表、DAO、缓存、下载
└── tools/               # srcli 相关（独立 bin）
test/
├── fixtures/mock-server # 三媒体假数据 + 故障注入
└── smoke/               # 四链路断言
```

### E　交接清单（交付时逐项打勾）

1. 协议文档与实现一致（附录 A/B/C 可逐字段对照）。
2. srcli smoke 全绿输出贴出。
3. V1–V12 验收表逐项结果。
4. 备份 JSON 样例与导入导出 diff。
5. 已知问题清单与下版计划（v1.1：QuickJS 档位、WebDAV 同步、投屏）。

## 附录 F　术语对照（两套命名）

| 本文（参考实现 B） | 完善版（项目主线） | 备注 |
|---|---|---|
| `Source.register` | `Park.register` | 入口注册 |
| `source.json` / `id` | manifest 内联 / `key` | 单文件 .js，无独立 manifest |
| `hosts` | `domains` | 语义一致：网络白名单 |
| `bridge.fetch` / `bridge.store` | `this.http.text/json` / `ParkExt.storage` | 能力等价 |
| `bridge.log / auth / now` | `ParkExt.log / auth / now` | 本文思路被采纳后的命名 |
| `mediaKind: []` | `type` 多条目录条目 | 多类型源表达方式不同 |
| `apiVersion: 1` | `apiVersion: 2` | 不兼容，需 adapter |
| `E_HOST / E_LIMIT / E_AUTH` | 同名（已采纳） | 错误码已对齐 |
| `next` 游标分页 | 页码分页 + 可选游标 | adapter 的主要损耗点之一 |

## 附录 G　实现映射表（章 → 你要产出的东西）

> 照着这张表建文件，可以保证目录结构、职责边界与第 3 章一致，也方便验收时逐项对照。

| 章 | 产出物 | 判据 |
|---|---|---|
| 3 | `lib/app/`、`lib/domain/`、`lib/runtime/`、`lib/data/`、`lib/ui/` 骨架与依赖注入 | 依赖方向单向；grep 无反向 import |
| 4 | `runtime/protocol/manifest.dart`、`schema.dart`、`errors.dart`；`test/protocol/` | 12 条形状用例 + 错误码穷举表通过 |
| 5 | `runtime/pool.dart`、`host.dart`、`breaker.dart` | V5 / V14：池上限、软硬线、熔断、空闲回收 |
| 6 | `runtime/bridge.dart`（白名单六个方法） | V4 / V13：白名单外一律 E_HOST，禁用 API 不存在 |
| 7 | `data/net/limiter.dart`、`retry.dart`、`cache_l1.dart` | 限速 4/150ms、Retry-After、域名切换单测 |
| 8 | `media/image_pipeline.dart`、`novel_layout.dart`、`player.dart` | V6–V8；连读 50 章不 OOM，进度误差 < 1 s |
| 9 | `data/db/*.drift`、`migration/`、`backup.dart` | 迁移只做加法；备份导出/导入 diff 为空 |
| 10 | `ui/pages/` 十个页面 + 路由 | 页面清单与第 10 章一一对应，不多不少 |
| 11 | `ui/tokens/`（间距、圆角、字号、色板、动效） | 组件内无魔法数；grep 十六进制色值只在 tokens |
| 12–13 | `tools/index_check.dart`、安装/更新/回滚逻辑 | 离线安装、更新、三次失败自动回滚 |
| 14 | `tools/srcli/`（new / lint / pack / smoke）+ `test/fixtures/mock-server` | 四命令可用；smoke 覆盖 12 主路径 + 4 错误路径 |
| 15 | `test/smoke/`、性能脚本 | V1–V12 逐项可判定 |
| 18 | `.github/workflows/ci.yml`（三条规则）+ 发布 checklist | 三条 CI 规则命中即失败；checklist 六项齐全 |

> 建议提交顺序与阶段一一对应：P1 提交协议与运行时，P2 提交四链路，P3 提交 UI 与媒体，P4 提交工具链与 CI。每个 PR 自带 smoke 输出。
