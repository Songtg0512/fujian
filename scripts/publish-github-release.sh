#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OWNER="Songtg0512"
REPO="fujian"
TAG="${1:-v1.2.0}"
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

> 浮生半日，一笺山水；一键切换，元气次元。栖于屏缘，触之即展。

### v1.2.0 核心更新
- **全新「宋韵水墨 ⇄ 卡通动漫」双流派全套切换**：
  - 在完整保留**宋韵宣纸水墨山水**的同时，新增**「卡通动漫」**全套视觉世界，内置 **A · 萌宠手账风**（奶油点阵纸、草莓和纸胶带、白边贴纸、猫耳/肉垫贴边微签）与 **B · 波普漫画风**（`2.5pt` 纯黑 G 笔描边、错位硬阴影、波普网点速度线、尖角台词气泡、漫格斜签）；
  - 顶部菜单栏面板、设置页侧栏与边缘微签右键菜单均可 **1 秒一键切换**——配色材质、圆润漫体字、贴边微签（动漫 5 式 / 水墨 6 式）、悬停气泡（动漫 4 式 / 水墨 5 式）、到点提醒卡（动漫 3 式 / 水墨 5 式）、菜单栏图标与全界面按钮文案（`记一笔 / 搞定! / ★ K.O.!`）全套联动变换。
- **提醒时间选择器全面重做**：
  - 支持**键盘数字直接输入**（点击自动全选，连续敲入 `1835` 自动填入 `18` 时并跳格填入 `35` 分，支持回车确认、上下方向键与鼠标滚轮调时）；
  - 新增 **24 小时（`00`–`23`）与 5 分钟（`:00`–`:55`）可视化点选面板**，两次点击即可选定任意提醒时刻。
- **Universal 2 双架构通用构建**：同时原生支持 **Apple Silicon（M 系芯片）与 Intel 芯片 Mac**。

### 下载与安装（macOS 14.0+ · Apple Silicon + Intel 通用）
1. 下载 **`FuJian-{tag}-macOS-{arch}.dmg`**，双击打开并将 **「浮笺.app」** 拖入 `Applications`（应用程序）；
2. 首次启动若提示「Apple 无法验证……」，先点 **「完成」**（勿点移到废纸篓），任选以下一种方式放行一次即可：
   - **图形界面**：打开 **「系统设置 → 隐私与安全性」**，滑到底部点击 **「仍要打开」**；
   - **终端一键放行**：
     ```bash
     xattr -cr "/Applications/浮笺.app" && open "/Applications/浮笺.app"
     ```

### SHA-256 校验值
```text
{checksums.strip()}
```
"""

payload = {
    "tag_name": tag,
    "target_commitish": "main",
    "name": f"浮笺 FuJian {tag} — 水墨国风 ⇄ 卡通动漫双流派通用版（Apple Silicon + Intel）",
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
