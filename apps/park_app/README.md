# apps/park_app（Flutter 壳 · P3 起）

P1/P2 不依赖这个目录：协议、运行时、fixture 与工具链都在纯 Dart 包里跑通。
Android WebView 实例池、drift 表与 10 个页面属于 P3（`SPEC.md` 0.3），届时按
`bootstrap.sh` 安装 Flutter 3.50.3 后在这里 `flutter create .` 建立工程。

约束（`SPEC.md` 第 3 章与 18.2 节）：

- 依赖方向 UI → Domain → Runtime → Storage，单向；
- 壳里不得出现任何站点名、域名、HTML 选择器（CI 规则 1、2 会拦）；
- 运行时后端只通过 `packages/park_runtime` 的 `EngineFactory` 接入：
  Android 用 WebView 池，桌面/CI 用 `NodeEngineFactory`（`harness/engine.js`），
  两者共用同一份 NDJSON 与桥契约（`docs/contracts/p1-api.md` 第 3 节）。
