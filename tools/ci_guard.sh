#!/usr/bin/env bash
# 三条 CI 规则（docs/spec/SPEC.md 18.2）—— bash + find/grep/sed，不引第三方。
#
# 规则1 壳代码零站点知识：扫 packages/ apps/ tools/，命中具体域名 / 站点名即失败。
# 规则2 零 HTML 选择器：同一范围，命中 querySelector / XPath / div. 等即失败。
# 规则3 错误码必须来自冻结表：扫 packages/ tools/，与 errors.dart 比对，表外码即失败。
#
# 排除（都写在 docs/contracts/p1-api.md 与本脚本注释里）：
#   fixtures/ docs/ test/  */tests/  .dart_tool/  build/  node_modules/
#   apps/*/android|ios|web|linux|macos|windows/（flutter create 生成的平台脚手架，
#     里面必然有命名空间 URL 与 gradle 分发地址，不属于「壳代码」）
#   *.iml  gradlew  gradlew.bat（IDE / gradle 生成物）
#   apps/*/assets/*.json（源目录数据：用户自己的 index.json 快照，属 SPEC 18.2 明确豁免的「配置文件」；
#     壳代码里仍不许出现地址，索引 URL 由 main.dart 注入）
#   *.md（文档里写域名是正常的）  pubspec.lock（pub 生成的，含镜像地址）
#   ci_guard.sh 自身（它就是规则文本，必然包含被禁的字符串）
#
# 规则1 的白名单是 RFC 2606 保留域与回环地址：example.invalid / *.invalid /
# localhost / 127.0.0.1 / 0.0.0.0。它们不可能指向真实站点，占位符用它们最安全。
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
cd "$ROOT" || { echo "无法进入仓库根"; exit 1; }

fail=0
violation() { printf '✗ %s\n' "$*"; fail=$((fail + 1)); }

mapfile -t files < <(
  find packages apps tools -type f \
    -not -path '*/fixtures/*' \
    -not -path '*/docs/*' \
    -not -path '*/test/*' \
    -not -path '*/tests/*' \
    -not -path '*/.dart_tool/*' \
    -not -path '*/build/*' \
    -not -path '*/node_modules/*' \
    -not -path '*/android/*' \
    -not -path '*/ios/*' \
    -not -path '*/web/*' \
    -not -path '*/linux/*' \
    -not -path '*/macos/*' \
    -not -path '*/windows/*' \
    -not -name '*.md' \
    -not -name '*.iml' \
    -not -name 'gradlew' \
    -not -name 'gradlew.bat' \
    -not -path 'apps/*/analysis_options.yaml' \
    -not -name 'pubspec.lock' \
    -not -path '*/assets/*.json' \
    -not -name '*.png' \
    -not -name '*.jpg' \
    -not -name '*.zip' \
    -not -name 'ci_guard.sh' \
    2>/dev/null | sort
)

if [ "${#files[@]}" -eq 0 ]; then
  echo "✗ 没有可扫描的文件（packages/ apps/ tools/ 都为空？）"
  exit 1
fi

# ---------------------------------------------------------------- 规则1
rule1_re='https?://|[[:alnum:]_.-]+\.(com|net|org|lan)([^[:alnum:]]|$)'

# 把白名单地址从行里抹掉，再看还剩不剩命中。
# 允许两类：RFC 2606 保留域/回环（占位符），以及**基础设施镜像**
# （pub.flutter-io.cn / storage.flutter-io.cn / registry.npmmirror.com / github.com / api.github.com）——
# 后者是构建工具链的下载地址，不是「站点知识」，与 SPEC 18.2 规则1 的意图无关。
scrub_allowed() {
  sed -E \
    -e 's#https?://(pub\.flutter-io\.cn|storage\.flutter-io\.cn|registry\.npmmirror\.com|github\.com|api\.github\.com)[^[:space:]"]*##g' \
    -e 's#(^|[^[:alnum:]_.-])(pub\.flutter-io\.cn|storage\.flutter-io\.cn|registry\.npmmirror\.com|github\.com|api\.github\.com)([^[:alnum:]_.-]|$)#\1\3#g' \
    -e 's#https?://(example\.invalid|localhost|127\.0\.0\.1|0\.0\.0\.0)[^[:space:]"]*##g' \
    -e 's#[[:alnum:]_.-]+\.invalid([^[:alnum:]]|$)#\1#g' \
    -e 's#(^|[^[:alnum:]_.-])(localhost|127\.0\.0\.1|0\.0\.0\.0)([^[:alnum:]_.-]|$)#\1\3#g'
}

for f in "${files[@]}"; do
  while IFS= read -r hit; do
    ln="${hit%%:*}"
    text="${hit#*:}"
    if ! printf '%s' "$text" | scrub_allowed | grep -qE "$rule1_re"; then
      continue
    fi
    snippet="$(printf '%s' "$text" | sed -E 's/^[[:space:]]+//' | cut -c1-120)"
    violation "规则1（域名/站点名）$f:$ln $snippet"
  done < <(grep -nIE "$rule1_re" "$f" 2>/dev/null || true)
done

# ---------------------------------------------------------------- 规则2
rule2_re='querySelector|querySelectorAll|XPath|xpath|getElementById|getElementsBy[A-Za-z]*|innerHTML|outerHTML|cssSelector|div\.|span\.'

for f in "${files[@]}"; do
  while IFS= read -r hit; do
    ln="${hit%%:*}"
    text="${hit#*:}"
    snippet="$(printf '%s' "$text" | sed -E 's/^[[:space:]]+//' | cut -c1-120)"
    violation "规则2（HTML 选择器）$f:$ln $snippet"
  done < <(grep -nIE "$rule2_re" "$f" 2>/dev/null || true)
done

# ---------------------------------------------------------------- 规则3
errors_file='packages/park_protocol/lib/src/errors.dart'
if [ ! -f "$errors_file" ]; then
  echo "✗ 找不到冻结表：$errors_file"
  exit 1
fi
frozen="$(grep -oE 'E_[A-Z][A-Z0-9_]*' "$errors_file" | sort -u)"
if [ -z "$frozen" ]; then
  echo "✗ 冻结表为空：$errors_file"
  exit 1
fi

# 只认「独立」的码字面量：前面不能紧贴字母数字下划线，否则
# FLUTTER_STORAGE_BASE_URL 里的 E_BASE_URL 会被误判成错误码。
code_re='(^|[^A-Za-z0-9_])E_[A-Z][A-Z0-9_]*'
for f in "${files[@]}"; do
  while IFS= read -r code; do
    if ! printf '%s\n' "$frozen" | grep -qx -- "$code"; then
      violation "规则3（错误码不在冻结表）$f: $code"
    fi
  done < <(grep -oE "$code_re" "$f" 2>/dev/null | sed -E 's/^[^A-Z_]*//' | sort -u)
done

# ---------------------------------------------------------------- 汇总
echo "扫描 ${#files[@]} 个文件 ｜ 冻结错误码 $(printf '%s\n' "$frozen" | wc -l) 个"
if [ "$fail" -gt 0 ]; then
  echo "✗ 三条 CI 规则共 $fail 处违规"
  exit 1
fi
echo "✓ 三条 CI 规则全部通过"
exit 0
