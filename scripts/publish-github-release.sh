#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OWNER="Songtg0512"
REPO="fujian"
TAG="${1:-v1.1.1}"
ARCH="universal"

DMG_FILE="$ROOT/dist/FuJian-${TAG}-macOS-${ARCH}.dmg"
ZIP_FILE="$ROOT/dist/FuJian-${TAG}-macOS-${ARCH}.zip"
SUM_FILE="$ROOT/dist/SHA256SUMS.txt"

if [[ ! -f "$DMG_FILE" || ! -f "$ZIP_FILE" || ! -f "$SUM_FILE" ]]; then
  echo "==> Building release packages for ${TAG}..."
  ./scripts/package-release.sh "$TAG"
fi

TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
if [[ -z "$TOKEN" ]]; then
  read -rsp "请输入 GitHub Personal Access Token (需具备 ${OWNER}/${REPO} 仓库写权限): " TOKEN
  echo ""
fi

if [[ -z "$TOKEN" ]]; then
  echo "Error: GitHub Token 不能为空。" >&2
  exit 1
fi

git remote set-url origin "https://github.com/${OWNER}/${REPO}.git"

echo "==> 1/3 推送 main 分支与 ${TAG} 标签至 https://github.com/${OWNER}/${REPO}.git ..."
BASIC_AUTH="$(printf 'x-access-token:%s' "$TOKEN" | base64 | tr -d '\n')"
git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic ${BASIC_AUTH}" \
  push -u origin main --tags

echo "==> 2/3 创建或更新 GitHub Release (${TAG}) ..."
CHECKSUMS="$(cat "$SUM_FILE")"
PAYLOAD_FILE="$(mktemp "${TMPDIR:-/tmp}/fujian-release-payload.XXXXXX.json")"
RESP_FILE="$(mktemp "${TMPDIR:-/tmp}/fujian-release-resp.XXXXXX.json")"
trap 'rm -f "$PAYLOAD_FILE" "$RESP_FILE"' EXIT

python3 - "$TAG" "$ARCH" "$CHECKSUMS" "$PAYLOAD_FILE" <<'PY'
import json
import sys

tag, arch, checksums, out_path = sys.argv[1:5]
body = f"""## 浮笺 · FuJian {tag}

> 浮生半日，一笺山水。栖于屏缘，触之即展。

### 核心亮点
- **六式屏缘微签**：`枯笔墨锋`（默认 18pt 飞白竖墨线）、`疏枝点梅`、`古画骑缝`、`水晕墨章`、`野渡扁舟`、`分类卷章`；
- **五式单笺悬停抽展**：`烟岚云笺`、`立轴花笺`、`远山叠嶂`、`一叶浮竹`、`云破满月`（光标触一展一，8pt 净距零遮挡，原位直接点击「`✓ 已毕`」一键完结并支持撤回）；
- **宣纸编辑笺 & 宋刻司晨择时笺**：支持全纸面留白自由拖拽与推缘吸附换边，内置宋刻七列月历、更漏时分步进与十二时辰读数；
- **五式司晨响笺主动提醒**：1 秒级准点巡检 + 无焦点打扰提醒笺 + 清磬提示音 + 系统通知双通道（`溪山司晨 / 日晷圭影 / 朱丝尺牍 / 破晓云山 / 素简横卷`）；
- **居中山水笺匣总览 & 本地优先 CLI**：预置 `案头 / 待办 / 灵感 / 拾遗` 四卷，支持拖拽归卷、一键落印「已毕」及 `fujian-cli` JSON 自动化。

### 下载与安装（macOS 14.0+ · Universal 通用版：原生支持 Apple Silicon M 系芯片 + Intel 芯片）
1. 下载 **`FuJian-{tag}-macOS-{arch}.dmg`**，双击打开并将 **「浮笺.app」** 拖入 `Applications`；
2. 首次启动前若遇 macOS 未公证拦截，在终端执行一次解除隔离属性即可：
   ```bash
   xattr -cr "/Applications/浮笺.app"
   open "/Applications/浮笺.app"
   ```

### SHA-256 校验值
```text
{checksums.strip()}
```
"""

payload = {
    "tag_name": tag,
    "target_commitish": "main",
    "name": f"浮笺 FuJian {tag} — Universal 通用版（支持 Apple Silicon + Intel Mac）",
    "body": body,
    "draft": False,
    "prerelease": False,
}
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(payload, f, ensure_ascii=False)
PY

HTTP_CODE="$(curl -sS -o "$RESP_FILE" -w "%{http_code}" \
  -X POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "X-GitHub-Api-Version: 2022-11-28" \
  "https://api.github.com/repos/${OWNER}/${REPO}/releases" \
  --data-binary "@${PAYLOAD_FILE}")"

if [[ "$HTTP_CODE" == "422" ]]; then
  # Release for tag already exists; fetch it
  HTTP_CODE="$(curl -sS -o "$RESP_FILE" -w "%{http_code}" \
    -H "Accept: application/vnd.github+json" \
    -H "Authorization: Bearer ${TOKEN}" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "https://api.github.com/repos/${OWNER}/${REPO}/releases/tags/${TAG}")"
fi

if [[ "$HTTP_CODE" != "200" && "$HTTP_CODE" != "201" ]]; then
  echo "Error: 创建 Release 失败 (HTTP ${HTTP_CODE}):" >&2
  cat "$RESP_FILE" >&2
  exit 1
fi

RELEASE_ID="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$RESP_FILE")"
HTML_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["html_url"])' "$RESP_FILE")"

echo "==> 3/3 上传安装包附件至 Release #${RELEASE_ID} ..."
for ASSET in "$DMG_FILE" "$ZIP_FILE" "$SUM_FILE"; do
  FILENAME="$(basename "$ASSET")"
  case "$FILENAME" in
    *.dmg) CTYPE="application/x-apple-diskimage" ;;
    *.zip) CTYPE="application/zip" ;;
    *)     CTYPE="text/plain; charset=utf-8" ;;
  esac

  # Delete existing asset with same name if re-running
  EXISTING_ASSET_ID="$(python3 - "$RESP_FILE" "$FILENAME" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
for a in data.get("assets", []):
    if a.get("name") == sys.argv[2]:
        print(a["id"])
        break
PY
)"
  if [[ -n "$EXISTING_ASSET_ID" ]]; then
    curl -sS -X DELETE \
      -H "Accept: application/vnd.github+json" \
      -H "Authorization: Bearer ${TOKEN}" \
      -H "X-GitHub-Api-Version: 2022-11-28" \
      "https://api.github.com/repos/${OWNER}/${REPO}/releases/assets/${EXISTING_ASSET_ID}" >/dev/null
  fi

  echo "   Uploading ${FILENAME} ..."
  curl -sS --fail \
    -X POST \
    -H "Accept: application/vnd.github+json" \
    -H "Authorization: Bearer ${TOKEN}" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "Content-Type: ${CTYPE}" \
    "https://uploads.github.com/repos/${OWNER}/${REPO}/releases/${RELEASE_ID}/assets?name=${FILENAME}" \
    --data-binary "@${ASSET}" >/dev/null
done

echo ""
echo "发布完成！Release 页面：${HTML_URL}"
