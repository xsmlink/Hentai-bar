# 任务：P3-c 媒体管线与三个阅读器（漫画 / 小说 / 视频）

## 调度安排
- **速记**：`S0→S6 | 审计:源码级+短测 | 验证:flutter analyze+test+APK | 时间盒:0.5d | 重排:验收变/风险命中/到点`
- 入口段：S0（验收已由 SPEC 8.1–8.3 给定，不重开设计）
- 覆盖段：S1（读规格）→ S3 → S4 → S5
- 审计深度：源码级 + 短测（媒体解码/分页边界）
- 验证范围：`flutter analyze` 0 issue、`flutter test` 全绿、`tools/build_apk.sh` 能出包
- 时间盒：0.5 天；到点未完成先交付已通过部分并报告
- 并行：与 `p3c-wiring` 并行；写范围见下，禁止交叉
- 记录位置：本文件 + `docs/p3-notes.md`
- 重新调度条件：需要 Flutter 之外的新依赖 / 验收口径变化 / 同处两次失败
- 父任务：P3（SPEC 0.3）；来源：用户「继续」

## 目的
把 `park_media` 的纯函数接到 Flutter：漫画纵向阅读器、小说排版阅读器、视频播放器抽象，
使 P3 的 V6–V8 可判定（连读不 OOM、字号切换进度不丢、断点续播误差 < 1 s 的接口前提）。

## 验收标准（可测）
- [ ] 漫画：纵向连续滚动、双击 2x、±2 页预加载、按 `park_media.detectInsets` 裁白边（可关）、页号悬浮条；50 章连读脚本（headless widget test 模拟 200 页）不超内存阈值（用页数/解码后字节上限断言）
- [ ] 小说：`park_media.paginate` 分页、字号 14–26 切换后 `charOffset` 不丢、三档翻页（仿真/滚动/无动画）、目录抽屉
- [ ] 视频：只暴露 `PlayerController` 抽象（play/pause/seek/setQuality/setSubtitle），实现一个基于 `video_player` 的适配器与一个 fake（测试用），断点续播按秒落库
- [ ] 三个阅读器都有 widget 测试；`flutter analyze` 0 issue

## 非目标
- 真实站点抓取、DRM、转码；下载队列（属 `p3c-wiring`）

## 约束与假设
- 只用已批准依赖：`flutter_riverpod`、`park_protocol`、`park_media`、`video_player`（SPEC 1.1 视频项，v1.0 允许先上 video_player）
- 不碰 `lib/app/**`、`lib/main.dart`、`lib/ui/tokens/**`、`lib/data/**`、`lib/domain/**`

## 影响面与风险（写范围）
- `apps/park_app/lib/media/**`、`apps/park_app/lib/ui/pages/reader_*.dart`、`apps/park_app/lib/ui/widgets/media_*.dart`、`apps/park_app/test/media/**`
- 风险：长图解码内存（按 SPEC 4000 px 切片 + 解码宽度上限）；测试环境无真实图片解码 → 用可注入解码器

## 验证方式
- `cd apps/park_app && flutter analyze && flutter test`
- `bash tools/build_apk.sh` 仍能出包（回归）
