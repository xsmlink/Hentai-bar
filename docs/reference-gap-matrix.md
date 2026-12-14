# 参考基线与能力差距矩阵（P3 → P4）

> 目标：Park 以 Hentai-Park 的完整本地客户端能力为基线，综合 VeneraX（漫画阅读）、Legado（书源/小说阅读）、Han1meViewer（视频客户端）与 Stringers / LiquidGlass（视觉与交互），形成可持续实现路线。
> 参考证据：
> - [Hentai-Park README](https://github.com/twobirdsfly/Hentai-Park) 的功能表列出跨站检索、阅读观看、收藏追更、离线下载导出、榜单反搜、评论弹幕、翻译过滤、隐私备份等。
> - [Legado README](https://github.com/huajideshutiao/legado) 列出自定义书源、发现/搜索、订阅追更、本地 TXT/EPUB、阅读排版、翻页/TTS/替换净化。
> - [Han1meViewer README](https://github.com/daisukiKaffuChino/Han1meViewer) 列出多播放引擎、画质/倍速/续播/PiP/投屏、下载、历史、列表、评论、订阅、设置与隐私。
> - [LiquidGlass README](https://github.com/ybouane/liquidglass) 提供 blur/refraction/chromatic aberration/fresnel/edge highlight/floating/button 等视觉模型；移动端采用原生近似实现，不引入 WebGL。
> - `docs/reference-tree.json` 保存五个参考仓库当前文件树的机器可读快照。

## 结论先行

现有 Park 已有协议、运行时、fixture、存储、下载状态机、三类阅读器与四页基础壳，形成了**可扩展地基**；和 Hentai-Park 相比，当前缺口主要集中在「真实源/插件生态、发现与详情、内容类型统一模型、订阅更新、丰富阅读器、播放器高级能力、备份安全、隐私与完整导航」——四页 demo 还远未达到产品基线。

## 能力矩阵

| 能力域 | Hentai-Park 基线 | 参考强化点 | 当前 Park | 目标实现 | 优先级 |
|---|---|---|---|---|---|
| 发现首页 | 分类、继续看、更新、榜单、横滑卡片 | Hanime 首页/筛选；Stringers 分层动效 | 仅书架/历史/下载/设置 | 首页 + 分类频道 + 继续看 + 更新 + 榜单 + 空态/离线态 | P0 |
| 聚合搜索 | 多源搜索、标签/链接/番号、搜索历史 | VeneraX 聚合搜索、Legado 搜索规则 | 协议有 search，UI 无 | 搜索框、建议、历史、筛选、分页、结果分组/合并 | P0 |
| 作品详情 | 资料、章节、评论、推荐、收藏、下载 | VeneraX 章节与评论；Hanime 详情/推荐 | 协议有 detail，UI 无 | 通用详情页 + mediaKind 专区 + 操作菜单 | P0 |
| 源/插件 | 多源、插件管理、更新、登录/代理 | Legado 自定义书源/规则；HentaiPark source assets | 只有本地 demo fixture | 源商店/本地安装/索引/权限/日志/回滚/登录 WebView | P0 |
| 内容类型 | 图集、漫画、小说、视频、音声、游戏 | HentaiPark 五类；Hanime 视频 | comic/novel/video 协议已定 | comic / novel / video 先完整；audio/game 接统一扩展点 | P1 |
| 漫画阅读 | 滚动、分页、双页、裁白边、导出、翻译 | VeneraX 连续阅读、章节评论、AI 翻译 | 阅读器与纯函数已有 | 阅读设置、图片预览、双页/RTL、翻译层、评论入口、CBZ/PDF 导出 | P0 |
| 小说阅读 | 排版、翻页、滚动、书签、批注、TTS、替换净化 | Legado 高度可定制排版/书源/替换 | 分页纯函数与阅读器已有 | 完整控制面板、目录、书签/批注、TTS、替换规则、TXT/EPUB 导入 | P0 |
| 视频播放 | 选集、清晰度、倍速、续播、PiP、后台/投屏 | Hanime 多引擎、PiP、投屏、ECH/代理诊断 | PlayerController + video_player 基础 | 播放器设置、缓存、PiP、后台、投屏抽象、字幕/弹幕层 | P1 |
| 图像/反搜 | 图片预览、反向搜索 | HentaiPark reverse image；VeneraX image tools | 图片管线已有 | 本地图片导入、裁剪、反搜适配器、历史、隐私提示 | P1 |
| 书架 | 分组、收藏、更新、最近、离线库 | VeneraX folder tree；HentaiPark updates | favorites/recent 基础 | 分组树、批量操作、更新筛选、标签、排序、导出 | P0 |
| 订阅追更 | 作者/频道/关键词、更新通知 | HentaiPark Subscription；Hanime MyList | 无 | 订阅模型、定时刷新、通知、失败重试、离线摘要 | P1 |
| 下载 | 队列、暂停、断点、分类、导出 | HentaiPark/VeneraX/Legado | 状态机 + CBZ 已有 | 下载中心搜索/排序/分类、媒体缓存、前台任务、失败诊断 | P0 |
| 备份/同步 | 加密备份、合并恢复、WebDAV/本地 | HentaiPark .parkbak；Legado AES/WebDAV | JSON 备份已冻结 | 加密备份、冲突合并、导入预览、WebDAV 可选、凭据隔离 | P1 |
| 隐私 | 应用锁、无痕、封面模糊、防截屏 | HentaiPark privacy；Hanime secure settings | 无 | 生物识别/密码锁、隐私模式、模糊封面、敏感日志过滤 | P1 |
| 翻译/过滤 | 标题/正文/标签/评论/字幕、词包、屏蔽 | VeneraX AI 翻译；Legado replace rules | 无 | TranslationProvider、替换规则引擎、标签词包、逐段缓存 | P1 |
| 评论/弹幕 | 评论、回复、弹幕 | HentaiPark/Hanime | 无 | 协议可选扩展、只读优先、权限与发送确认 | P2 |
| 游戏/音声 | 网页游戏、音声播放与下载 | HentaiPark | 无 | 统一 mediaKind 扩展，不阻塞 P0 | P3 |
| 设置/诊断 | 网络、代理、缓存、播放器、阅读、更新、日志 | Hanime 分组设置；Legado 全面阅读设置 | 基础设置 | 分组搜索设置、诊断页、插件日志、缓存/网络/播放/隐私 | P0 |
| 导航/UI | 完整移动/平板布局、预测返回、动态状态 | Hanime Navigation 3；Stringers 设计系统 | 四页命名路由 | 5-tab：发现/搜索/书架/下载/我的；平板双栏；统一详情/阅读栈 | P0 |
| 视觉 | Material 3、一致性、动效 | Stringers design-md；LiquidGlass | Token + 深色默认 | 原生 glass surface、动态背景、层次光晕、动效状态机、减少过度玻璃 | P1 |
| 测试/诊断 | 真实源、UI、性能、回退 | 参考库大量测试/脚本 | fixture + 单测 | 每项能力有 fake/fixture/widget/integration 四层证据 | P0 |

## 统一产品信息架构（重排）

```text
发现
├─ 推荐 / 继续看 / 最近更新 / 榜单
├─ 分类（漫画 / 小说 / 视频 / 音声 / 游戏）
└─ 源频道
搜索
├─ 搜索建议 / 历史 / 粘贴链接或编号直达
├─ 筛选（媒体 / 源 / 标签 / 排序）
└─ 聚合结果 → 详情
书架
├─ 收藏 / 分组 / 更新 / 最近阅读 / 离线库
└─ 批量下载 / 导出 / 移动 / 合并
下载
├─ 全部 / 进行中 / 已完成 / 失败
├─ 搜索 / 排序 / 分类 / 清理缓存
└─ 任务详情 / 重试 / 断点
我的
├─ 源与插件 / 订阅 / 备份恢复
├─ 阅读设置 / 播放设置 / 网络与代理
├─ 隐私 / 主题 / 语言 / 诊断 / 关于
└─ AI 服务（可选，默认离线）
```

## 依赖与复用原则

1. 参考项目只吸收**能力、交互模型与架构经验**；不复制其站点适配、品牌资源、代码或不可兼容的许可证内容。
2. Park 的 `park_protocol` 继续作为统一内容契约；插件负责源知识，壳负责通用能力。
3. 新能力先进入 Domain 接口与 fake/fixture，再接真实存储和 UI；避免页面直接依赖 drift 或网络。
4. Stringers 的 glass 视觉转成 Flutter 原生 `BackdropFilter` / 半透明 surface / 高光边缘 / 阴影，设置降级为普通 Material surface。
5. Hentai-Park 的真实源资产作为「功能审计参考」，不直接搬入本仓库；具体插件必须经过 manifest、权限、域名白名单与 lint。

## 分阶段重排

### P3-c（当前）

- 接 `park_data` 真仓库到 providers；下载中心接入真实状态流。
- 统一导航壳：发现、搜索、书架、下载、我的五个主入口。
- 接入已完成的漫画/小说/视频阅读器。
- 作品详情与章节列表作为三类媒体共同入口。

### P3-d

- 源/插件管理、索引安装、权限、日志、更新回滚。
- fixture 扩为 comic/novel/video 的完整详情与章节操作。
- 订阅、更新、通知、缓存策略。

### P4

- 加密备份、导入预览、冲突合并；阅读/播放/隐私全量设置。
- PiP/后台/投屏抽象、TTS、翻译与替换规则。
- 平板双栏、无障碍、性能与真机回归。

### P5（扩展）

- 音声、游戏、评论/弹幕、反向图片搜索、WebDAV、多设备同步。

## 本轮审计结论

当前四页 APK 可以作为安装验证包，但不能称为 Hentai-Park 功能等价版。接下来交付口径改为：每一阶段必须同时给出「能力矩阵中新增的域」「用户可走的真实路径」「对应测试与 APK 验证」，不能只报告代码行数或单元测试数量。
