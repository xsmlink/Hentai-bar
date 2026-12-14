#!/usr/bin/env bash
# 推送仓库并触发 GitHub Actions 出 release APK，然后把产物下载回来。
#
# 前提：本机有 token 与仓库地址（不写进仓库、不打印 token）：
#   printf '%s' 'github_pat_xxx' > /root/.dsh/github_token && chmod 600 /root/.dsh/github_token
#   printf '%s' 'owner/repo'      > /root/.dsh/github_repo  && chmod 600 /root/.dsh/github_repo
#
# 用法：
#   bash tools/github_release.sh                 # 推送 → 触发 workflow → 等 → 下载 APK
#   bash tools/github_release.sh --push-only     # 只推送
#   bash tools/github_release.sh --download-only # 只等最近一次运行并下载
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOKEN_FILE="${TOKEN_FILE:-/root/.dsh/github_token}"
REPO_FILE="${REPO_FILE:-/root/.dsh/github_repo}"
WORKFLOW="release-apk.yml"
OUT="${OUT:-/sdcard/Download/DSH-Go/park-app-release.apk}"

MODE="${1:-all}"

[ -f "$TOKEN_FILE" ] || { echo "缺少 token 文件：$TOKEN_FILE"; exit 1; }
[ -f "$REPO_FILE" ] || { echo "缺少仓库文件：$REPO_FILE（内容形如 owner/repo）"; exit 1; }
TOKEN="$(tr -d '\r\n' < "$TOKEN_FILE")"
REPO="$(tr -d '\r\n' < "$REPO_FILE")"
[ -n "$TOKEN" ] && [ -n "$REPO" ] || { echo "token 或仓库为空"; exit 1; }

step() { printf '\033[1;36m[gh]\033[0m %s\n' "$*"; }

if [ "$MODE" != "--download-only" ]; then
  step "推送到 github.com/$REPO（token 走 http.extraheader，不落 .git/config）"
  cd "$ROOT" || exit 1
  AUTH="$(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
  git -c "http.extraheader=Authorization: Basic $AUTH" push "https://github.com/$REPO.git" HEAD:main --force-with-lease 2>&1 | tail -5
  rc=${PIPESTATUS[0]}
  [ "$rc" -eq 0 ] || { echo "推送失败（rc=$rc）"; exit "$rc"; }
  git remote remove origin 2>/dev/null || true
  git remote add origin "https://github.com/$REPO.git"
  [ "$MODE" = "--push-only" ] && { step "已推送，未触发构建"; exit 0; }
fi

step "触发 workflow：$WORKFLOW"
python3 - "$TOKEN" "$REPO" "$WORKFLOW" <<'PY'
import json, sys, urllib.request
token, repo, wf = sys.argv[1], sys.argv[2], sys.argv[3]
req = urllib.request.Request(
    f'https://api.github.com/repos/{repo}/actions/workflows/{wf}/dispatches',
    data=json.dumps({'ref': 'main'}).encode(),
    headers={'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json',
             'Content-Type': 'application/json'},
    method='POST')
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        print('dispatch', r.status)
except Exception as e:
    body = getattr(e, 'read', lambda: b'')()
    print('dispatch 失败：', e, body[:300])
    sys.exit(1)
PY
[ $? -eq 0 ] || exit 1

step "等待构建（最长 20 分钟）"
python3 - "$TOKEN" "$REPO" "$WORKFLOW" <<'PY'
import json, sys, time, urllib.request
token, repo, wf = sys.argv[1], sys.argv[2], sys.argv[3]
H = {'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json'}

def api(path):
    with urllib.request.urlopen(urllib.request.Request(f'https://api.github.com{path}', headers=H), timeout=30) as r:
        return json.load(r)

run = None
for _ in range(120):
    runs = api(f'/repos/{repo}/actions/workflows/{wf}/runs?per_page=1')['workflow_runs']
    if runs and runs[0]['status'] != 'queued':
        run = runs[0]; break
    if runs:
        run = runs[0]
    time.sleep(5)
if run is None:
    print('没有找到运行记录'); sys.exit(1)
print('run', run['id'], run['status'])
for _ in range(240):
    run = api(f"/repos/{repo}/actions/runs/{run['id']}")
    if run['status'] == 'completed':
        print('conclusion', run['conclusion'], run['html_url'])
        if run['conclusion'] != 'success':
            sys.exit(2)
        break
    time.sleep(5)
else:
    print('超时未完成'); sys.exit(3)

arts = api(f"/repos/{repo}/actions/runs/{run['id']}/artifacts")['artifacts']
if not arts:
    print('没有 artifact'); sys.exit(4)
url = arts[0]['archive_download_url']

# GitHub 的 artifact 下载会 302 到 Azure Blob；跟随重定向时必须去掉 Authorization，
# 否则 blob 侧返回 401（"Server failed to authenticate the request"）。
class NoAuthRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new = super().redirect_request(req, fp, code, msg, headers, newurl)
        if new is not None:
            for k in ('Authorization', 'authorization'):
                new.remove_header(k)
        return new

opener = urllib.request.build_opener(NoAuthRedirect)
with opener.open(urllib.request.Request(url, headers=H), timeout=120) as r:
    data = r.read()
open('/tmp/park-artifacts.zip', 'wb').write(data)
print('artifact', arts[0]['name'], len(data), 'bytes')
PY
rc=$?
[ "$rc" -eq 0 ] || exit "$rc"

step "解出 APK → $OUT"
python3 - "$OUT" <<'PY'
import os, shutil, sys, zipfile
out = sys.argv[1]
os.makedirs(os.path.dirname(out), exist_ok=True)
with zipfile.ZipFile('/tmp/park-artifacts.zip') as z:
    apks = [n for n in z.namelist() if n.endswith('.apk')]
    if not apks:
        print('artifact 里没有 APK：', z.namelist()[:5]); sys.exit(1)
    with z.open(apks[0]) as src, open(out, 'wb') as dst:
        shutil.copyfileobj(src, dst)
print('APK', out, round(os.path.getsize(out)/1024/1024, 1), 'MB')
PY
step "完成"
