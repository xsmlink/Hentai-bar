# srcli —— 源插件工具链

`SPEC.md` 第 14 章的四件套：`new` / `lint` / `pack` / `smoke`。
只依赖 `park_protocol`（协议包），zip 与 sha256 都是自己实现的（不引 `archive` / `crypto`）。

```sh
dart pub get    # 在本目录或仓库根跑 tools/run_all_tests.sh 都可以
dart run tools/srcli/bin/srcli.dart help
```

## 四个命令

| 命令 | 作用 |
|---|---|
| `new <id> --dir <path>` | 生成 `source.json` / `main.js` / `README.md` / `assets/.gitkeep`。`--dir` 给父目录时建在 `<path>/<id>`；`--flat` 直接写进 `<path>`；`--force` 覆盖非空目录 |
| `lint <pluginDir>` | 静态检查，输出 `level file:line message`；有 error 退出码 1。`--json` 给机器读 |
| `pack <pluginDir> [--out <dir>]` | 按 SPEC 13.1 打 stored zip，stdout 打印可粘进 `index.json` 的条目（8 字段），stderr 提示替换 `url` 占位 |
| `smoke [pluginDir ...]` | 四链路 × 三媒体 + 四条错误路径；`--dry-run` 只打印矩阵，`--json` 出机器可读结果 |

退出码：`0` 成功 / `1` 校验失败 / `2` smoke 依赖未就绪 / `3` smoke 断言未接入 / `64` 用法错误。

## lint 规则（对应 SPEC 14 与 `docs/contracts/p1-api.md` 2）

1. manifest 用 `ManifestParser.parse` 校验，错误映射成 `error`（含 `apiVersion` 只支持 1）；
2. `hosts` 为空 → `warning`（骨架阶段可过，装包前必须补全）；`id` 与目录名不一致 → `warning`；
3. `main.js` 必须调用 `Source.register(` 且 `feed` / `search` / `detail` / `chapter` 四个键都在；
4. 禁用 API：`eval(`、`new Function`、`XMLHttpRequest`、`require(`、`process.`、`fetch(`、`WebSocket`、`importScripts` → `error`。**`bridge.fetch(` 放行**（前缀判定，不做字符串包含就误杀）；
5. `E_XXX` 字面量必须来自 `kFrozenErrorCodes`，否则 `error`。

## pack 产物

根目录只放 `source.json`、`main.js`（manifest 的 `entry`）、`assets/**`、`README.md`（存在才放）。
文件名 `<name>-<version>.zip`（`name` 去掉文件系统不友好字符；清空则退回 `id`）。
stdout 的条目字段顺序照 SPEC 13.2：`id / name / version / apiVersion / mediaKind / url / sha256 / size`；
`url` 是 `https://example.invalid/plugins/<文件名>` 占位（`.invalid` 是保留域），发布前必须替换。

## smoke 的现状（重要）

断言依赖 `packages/park_runtime`（`RuntimeHost` / `EngineFactory`）与 `harness/engine.js`，
两者不在本工具的写范围内。因此：

- 依赖缺文件 → 逐条打印 `依赖未就绪：<路径>`，退出码 **2**；
- 依赖齐了但断言没接 → 打印计划表 + 说明，退出码 **3**；
- 两种情况都不会伪造通过。

接法：实现 `SmokeBackend`（`Future<List<SmokeRow>> execute(List<SmokeRow> planned)` +
`close()`），把实例传给 `runSmoke(..., backend: ...)`。命令行、表格、JSON、退出码已经就位，
`test/smoke_test.dart` 里用假后端把两条分支都覆盖了。

## 目录

```
bin/srcli.dart            薄壳：参数 → runCli → exitCode
lib/src/cli.dart          参数解析与命令分发
lib/src/commands/         new / lint / pack / smoke
lib/src/manifest_io.dart  source.json 读取 + 空 hosts 降级为 warning
lib/src/zip_writer.dart   stored zip（手写 CRC32）
lib/src/sha256.dart       SHA-256（纯 Dart）
lib/src/report.dart       level file:line message + 退出码
lib/src/util.dart         路径 / 行号 / 仓库根
test/                     39 条单测（lint 规则、zip 结构、pack、new、smoke、CLI）
```

## 根目录的两个脚本

- `tools/ci_guard.sh`：三条 CI 规则（域名 / HTML 选择器 / 错误码冻结），本地可直接跑；
- `tools/run_all_tests.sh`：三个包依次 `pub get` + `analyze` + `test`，任一失败即非零退出。
  并行开发期包还没建出来时用 `SKIP_MISSING=1`，CI 里不要用。
