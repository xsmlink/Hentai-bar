# 任务：P3-c 真仓库接线 + 下载队列 + CBZ 导出

## 调度安排
- **速记**：`S0→S6 | 审计:源码级+短测 | 验证:flutter analyze+test+数据往返 | 时间盒:0.5d | 重排:验收变/风险命中/到点`
- 入口段：S0
- 覆盖段：S1（读 SPEC 9/13.1、park_data README）→ S3 → S4 → S5
- 审计深度：源码级 + 短测（迁移/进度/收藏不丢）
- 验证范围：`flutter analyze`、`flutter test`、`park_data` 已有 39 条测试不回归
- 时间盒：0.5 天
- 并行：与 `p3c-media` 并行，写范围互斥
- 记录位置：本文件 + `docs/p3-notes.md`
- 重新调度条件：`park_data` 接口不够用（要先改它，属跨范围，须回报）
- 父任务：P3；来源：用户「继续」

## 目的
把四页的假仓库换成 `park_data`（drift）真实现，并补下载队列与 CBZ 导出，
让「进度/收藏/书签不丢」这条不可变约定有可测路径。

## 验收标准（可测）
- [ ] `lib/data/drift/` 四个仓库实现，接 `park_data` 的 DAO；启动时打开数据库（路径由 `path_provider` 或注入），迁移失败有回退
- [ ] 下载队列服务：入队/暂停/继续/取消/重试、状态落 `downloads` 表、重启后状态可恢复（用内存 db 测试）
- [ ] CBZ 导出：复用 `park_media.cbzFileName`，导出后能被 zip 工具打开（用 `archive`？不允许——用 `park_media` 命名 + 自写 stored zip 或复用 srcli 的 zip_writer 代码拷一份到 app）
- [ ] 设置/备份恢复走 `park_data.backup`，导入导出 diff 为空（测试）
- [ ] `flutter test` 全绿；`park_data` 39 条不回归

## 非目标
- 真实网络下载（用本地 fixture 或假传输）；源管理/安装（第 13 章）

## 约束与假设
- 只用已批准依赖：`park_data`、`park_protocol`、`park_media`、`path_provider`（若要，先登记）、`flutter_riverpod`
- 不碰 `lib/app/**`、`lib/main.dart`、`lib/ui/**`、`lib/media/**`

## 影响面与风险（写范围）
- `apps/park_app/lib/data/drift/**`、`apps/park_app/lib/data/download/**`、`apps/park_app/lib/domain/**`（仅新增接口/实现，不改既有签名）、`apps/park_app/test/data/**`
- 风险：drift 在 Flutter 里要 `sqlite3_flutter_libs`（新依赖，需登记）；备份格式不可变

## 验证方式
- `cd apps/park_app && flutter analyze && flutter test`
- `cd packages/park_data && dart test`（回归 39 条）
