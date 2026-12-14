#!/usr/bin/env bash
# 本地 / CI 通用的全量测试入口：三个包依次 pub get + analyze + test，任一失败即非零退出。
#
# 用法：
#   bash tools/run_all_tests.sh
#   SRCLI_PACKAGES="packages/park_protocol tools/srcli" bash tools/run_all_tests.sh
#   SKIP_MISSING=1 bash tools/run_all_tests.sh     # 并行开发期：还没建出来的包先跳过
#
# 为什么默认「包不存在 = 失败」：CI 必须显式暴露「少了一个包」，
# 不能因为目录还没建就静默变绿。本地抢跑时才用 SKIP_MISSING=1。
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
# 需要国内镜像时自行 `export PUB_HOSTED_URL=...`——脚本里不写死任何域名：
# 壳仓库出现具体域名会被 ci_guard.sh 规则1 拦（SPEC 18.2）。

PACKAGES="${SRCLI_PACKAGES:-packages/park_protocol packages/park_runtime packages/park_media packages/park_data tools/srcli}"
SKIP_MISSING="${SKIP_MISSING:-0}"

fail=0
start_ts=$(date +%s)

for pkg in $PACKAGES; do
  dir="$ROOT/$pkg"
  if [ ! -d "$dir" ]; then
    if [ "$SKIP_MISSING" = "1" ]; then
      echo "-- 跳过（目录不存在）：$pkg"
      continue
    fi
    echo "✗ 包目录不存在：$pkg"
    fail=1
    continue
  fi

  echo "==> $pkg · dart pub get"
  if ! (cd "$dir" && dart pub get); then
    echo "✗ $pkg · pub get 失败"
    fail=1
    continue
  fi

  echo "==> $pkg · dart analyze"
  if ! (cd "$dir" && dart analyze); then
    echo "✗ $pkg · analyze 失败"
    fail=1
  fi

  if [ -d "$dir/test" ]; then
    echo "==> $pkg · dart test"
    if ! (cd "$dir" && dart test); then
      echo "✗ $pkg · test 失败"
      fail=1
    fi
  else
    echo "    （没有 test/ 目录，跳过 dart test）"
  fi
done

# Venera 源适配：真实源脚本（fixtures/venera/lanraragi.js）不改一字经适配器跑通四方法。
# 自带 mock，不连真实站点；需要 node（CI runner 自带）。
if command -v node >/dev/null 2>&1; then
  echo "==> harness · Venera 真实源探针"
  if (cd "$ROOT" && node harness/probe_venera.mjs); then
    echo "✓ Venera 探针通过"
  else
    echo "✗ Venera 探针失败"
    fail=1
  fi
else
  echo "-- 没有 node，跳过 Venera 探针"
fi

elapsed=$(( $(date +%s) - start_ts ))
if [ "$fail" -ne 0 ]; then
  echo "✗ 全量测试失败（${elapsed}s）"
  exit 1
fi
echo "✓ 全量测试通过（${elapsed}s）"
exit 0
