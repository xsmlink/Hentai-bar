#!/usr/bin/env bash
# 在 **aarch64 主机**（本项目开发机：Android proot）上构建可安装的 APK。
#
# 背景（详见 docs/p3-notes.md）：
#   - 官方 Flutter Linux 包只有 x86_64 引擎；本机把 bin/cache/dart-sdk 换成 arm64 Dart 3.14.3 后工具链可用；
#   - Android SDK 的 aapt2 / NDK 的 llvm-strip / 引擎的 gen_snapshot 都是 x86_64 二进制：
#       * aapt2   → 用 qemu-x86_64-static + x86_64 glibc 前缀跑（Gradle 里 aapt2FromMavenOverride）
#       * llvm-strip → 换成 aarch64-linux-gnu-strip 包装
#       * gen_snapshot（AOT）在 qemu 下 SIGSEGV → **release/profile 构建在本机不可行**，
#         这里出一份「debug 引擎 + strip 重签」的 arm64 APK（约 40 MB，可安装、可运行预览）
#   - 真正的 release 包请用 x86_64 机器或 .github/workflows/release-apk.yml（GitHub 上出包）。
#
# 用法：
#   bash tools/build_apk.sh                 # 出 APK 到 build/app/outputs/flutter-apk/park-app-arm64.apk
#   OUT=/sdcard/Download/DSH-Go bash tools/build_apk.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
APP="$ROOT/apps/park_app"
OUT="${OUT:-$APP/build/app/outputs/flutter-apk/park-app-arm64.apk}"

export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-arm64}"
export ANDROID_HOME="${ANDROID_HOME:-/opt/android-sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="/opt/flutter/bin:$JAVA_HOME/bin:$PATH"
export PUB_HOSTED_URL="${PUB_HOSTED_URL:-https://pub.flutter-io.cn}"
export FLUTTER_STORAGE_BASE_URL="${FLUTTER_STORAGE_BASE_URL:-https://storage.flutter-io.cn}"

step() { printf '\033[1;36m[apk]\033[0m %s\n' "$*"; }

step "构建 debug APK（仅 arm64）"
# aapt2 是 x86_64 二进制：用 qemu 包装版（见 docs/p3-notes.md），通过 Gradle 项目属性注入，
# 不写进 gradle.properties，避免把本机路径带给别人。
# 源索引地址用 --dart-define 传入（SPEC 18.2：仓库里不出现域名）。
# 不传就只带打包的离线快照（App 仍可用，装源时用快照里的 49 个源）。
#   PARK_CATALOG_INDEX='<你的源索引地址，指向一个 index.json>' bash tools/build_apk.sh
if [ -n "${PARK_CATALOG_INDEX:-}" ]; then
  step "源索引：已通过 PARK_CATALOG_INDEX 注入"
  DEFINE_ARGS=(--dart-define="PARK_CATALOG_INDEX=$PARK_CATALOG_INDEX")
else
  step "未设置 PARK_CATALOG_INDEX：只带离线源快照"
  DEFINE_ARGS=()
fi
(cd "$APP" && env ORG_GRADLE_PROJECT_android.aapt2FromMavenOverride=/opt/android-aapt2/aapt2 \
  flutter build apk --debug --target-platform android-arm64 \
    --build-name="${BUILD_NAME:-0.6.9}" \
    --build-number="${BUILD_NUMBER:-9}" \
    --dart-define="PARK_VERSION=${BUILD_NAME:-dev}" \
    "${DEFINE_ARGS[@]}")

APK="$APP/build/app/outputs/flutter-apk/app-debug.apk"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

step "解包 → strip 原生库 → 重打包（debug 引擎含符号，未 strip 会到 1.4 GB）"
(cd "$TMP" && unzip -q "$APK")
aarch64-linux-gnu-strip --strip-unneeded "$TMP/lib/arm64-v8a/libflutter.so"
rm -f "$TMP"/lib/arm64-v8a/libVkLayer_khronos_validation.so
rm -rf "$TMP/META-INF"
(cd "$TMP" && zip -qr -X "$TMP/unsigned.apk" .)

step "用 debug keystore 重签（Android 才肯装）"
KEYSTORE="${KEYSTORE:-$HOME/.android/debug.keystore}"
APKSIGNER="$ANDROID_HOME/build-tools/36.0.0/lib/apksigner.jar"
java -jar "$APKSIGNER" sign \
  --ks "$KEYSTORE" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey --v1-signing-enabled true --v2-signing-enabled true \
  "$TMP/unsigned.apk"

mkdir -p "$(dirname "$OUT")"
mv "$TMP/unsigned.apk" "$OUT"
step "完成：$OUT（$(du -h "$OUT" | cut -f1)）"
echo "安装：adb install -r \"$OUT\"（本机 adb 是 x86_64 二进制，跑不起来，请用手机文件管理器手动安装）"
