#!/usr/bin/env bash
# 墨屿 · Codemagic 触发/取件
# 用法：
#   export CM_TOKEN=xxxx
#   ./scripts/cm-build.sh           # 触发并等待，最后打印 ipa 路径
#   ./scripts/cm-build.sh status    # 只看最近一次构建状态
#   ./scripts/cm-build.sh list      # 列出 Codemagic 上的应用（拿 appId）
set -euo pipefail

API="https://api.codemagic.io"
TOKEN="${CM_TOKEN:-}"
WORKFLOW="${CM_WORKFLOW:-ios-native-glass}"
BRANCH="${CM_BRANCH:-main}"
REPO_NAME="${CM_REPO:-moyu-writer}"
OUT_DIR="${CM_OUT:-$PWD/dist-codemagic}"

if [ -z "$TOKEN" ]; then
  echo "缺少 CM_TOKEN。到 Codemagic → Settings → Integrations → Codemagic API 生成后："
  echo "  export CM_TOKEN=xxxx"
  exit 1
fi

call() { curl -sS -H "x-auth-token: $TOKEN" -H "Content-Type: application/json" "$@"; }

resolve_app() {
  if [ -n "${CM_APP_ID:-}" ]; then echo "$CM_APP_ID"; return; fi
  call "$API/apps" | python3 -c "
import sys,json,os
repo=os.environ['REPO_NAME']
d=json.load(sys.stdin)
apps=d.get('applications',d if isinstance(d,list) else [])
for a in apps:
    blob=json.dumps(a)
    if repo in blob:
        print(a.get('_id') or a.get('id')); raise SystemExit
print('')
"
}

case "${1:-build}" in
  list)
    call "$API/apps" | python3 -m json.tool | head -60
    exit 0
    ;;
  status)
    call "$API/builds?limit=1" | python3 -c "
import sys,json
d=json.load(sys.stdin)
b=(d.get('builds') or [None])[0]
if not b: print('没有构建记录')
else:
    print(b.get('_id'), b.get('status'), b.get('branch'))
"
    exit 0
    ;;
esac

APP_ID="$(resolve_app)"
if [ -z "$APP_ID" ]; then
  echo "在 Codemagic 上找不到包含 $REPO_NAME 的应用。"
  echo "先到 codemagic.io → Add application → 选 $REPO_NAME → 配置方式选 codemagic.yaml"
  exit 1
fi
echo "appId: $APP_ID  workflow: $WORKFLOW  branch: $BRANCH"

BUILD_ID=$(call -X POST "$API/builds" -d "{\"appId\":\"$APP_ID\",\"workflowId\":\"$WORKFLOW\",\"branch\":\"$BRANCH\"}" \
  | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('buildId') or d.get('_id') or '')")

if [ -z "$BUILD_ID" ]; then echo "触发失败"; exit 1; fi
echo "buildId: $BUILD_ID"
echo "网页：https://codemagic.io/app/$APP_ID/build/$BUILD_ID"

echo "等待构建（每 30s 查一次，最多 45 分钟）..."
for i in $(seq 1 90); do
  sleep 30
  ST=$(call "$API/builds/$BUILD_ID" | python3 -c "
import sys,json
d=json.load(sys.stdin)
b=d.get('build',d)
print(b.get('status',''))
")
  echo "  [$i] $ST"
  case "$ST" in
    finished) break ;;
    failed|error|canceled|timeout) echo "构建结束：$ST"; exit 2 ;;
  esac
done

mkdir -p "$OUT_DIR"
call "$API/builds/$BUILD_ID" > "$OUT_DIR/build.json"
python3 - "$OUT_DIR" <<'PY'
import json,os,sys
out=sys.argv[1]
d=json.load(open(os.path.join(out,'build.json')))
b=d.get('build',d)
arts=b.get('artefacts') or b.get('artifacts') or []
for a in arts:
    print(a.get('name'), a.get('url'))
PY
echo "--- 下载 ---"
IFS=$'\n'
for U in $(python3 -c "
import json,os
d=json.load(open('$OUT_DIR/build.json'));b=d.get('build',d)
for a in (b.get('artefacts') or b.get('artifacts') or []):
    print(a.get('url'))
"); do
  F="$OUT_DIR/$(basename "$U")"
  curl -sSL "$U" -o "$F" && echo "已下载 $F"
done
ls -lh "$OUT_DIR"/*.ipa 2>/dev/null || true
