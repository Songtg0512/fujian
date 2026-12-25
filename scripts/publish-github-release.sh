#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OWNER="Songtg0512"
REPO="fujian"
TAG="${1:-v1.4.0}"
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

### v1.4.0 核心更新
- **所见即所得（WYSIWYG）Markdown 图文编辑器**：
  - 无需在「编辑 / 预览」间来回切换：直接输入或粘贴 `##` 标题、`>` 引用块、`**加粗**`、`*斜体*`、`~~删除线~~`、`` `行内代码` ``、```` ```代码块``` ````、`- [ ]` 待办复选框、有序/无序列表、`---` 分割线与 `[链接](url)`，即刻自动渲染为富文本视觉排版并隐藏裸语法符号，落盘无损保存标准 Markdown；
  - 支持原位点击勾选复选框、`⌘B / ⌘I / ⌘E` 快捷格式切换、`⌘V` 直接粘贴截图/拖拽插图、双击内嵌图片或点击「原图 ↗」打开系统高清预览，以及顶栏一键复制富文本与纯文本（按住 `⌥` 点击可复制原始 Markdown 源码）。
- **应用内更新推送与一键热升级**：
  - 内置零依赖 GitHub Releases 自动巡检（`ETag` 缓存省流检测 + 休眠唤醒巡检），发现新版本自动推送三套主题化升级弹窗、macOS 系统通知与状态栏微印红点；
  - 点击 **「一键更新并重启」** 即可自动完成后台下载、`SHA-256` 校验、隔离属性解除、原子替换安装与自动重启（也可在菜单栏右键面板或「偏好规制」中随时手动检查更新）。
- **卡通动漫流派专属分类命名**：
  - 切换至卡通动漫流派时，默认四类卷宗自动切换为契合次元语境的专属名称（**A · 萌宠手账**：`日·日常 / 卡·打卡 / 萌·脑洞 / 贴·随手贴`；**B · 波普漫画**：`主·主线 / 任·任务 / 闪·脑洞 / 速·速记`），用户自定义或改名后的分类保持不变。
- **新手引导原位步进与卡片样式实景试览**：
  - 3 篇内置新手引导笺新增 **「← 上一步 / 下一步 → / ✓ 完成引导」** 原位切换栏（在引导笺上点击「落印已毕」亦自动推进至下一篇，无需反复开关三次）；
  - 将原「单笺展式 / 司晨响式」升级为直观易懂的 **「边缘悬停卡片 · 鼠标移至贴边条弹出」** 与 **「定时到点弹窗 · 便签到点时屏角弹出」**，配图形微标，且点击任意样式选项即刻在屏幕上弹出真实卡片试览效果。

> **⚠️ 老版本（`v1.3.0` 及更早）升级提示**：`v1.3.0` 及更早版本尚未内置自动更新模块，请手动下载一次 `v1.4.0` 并将 `浮笺.app` 拖入 `Applications` 选择 **「替换」**（便签、图片附件、自定义分类与偏好设置均独立存储，**100% 无损保留**）。升至 `v1.4.0` 后，后续版本均可直接在应用内收到推送并一键热升级。

### v1.3.0 ~ v1.2.0 重点特性回顾
- **本地图片附件与一步归卷**：支持 `⌘V` 粘贴截图离线落盘、顶栏一排直选分类标签栏、菜单栏左键直达历史总览，以及键盘直输与可视化矩阵点选提醒时刻；
- **「宋韵水墨 ⇄ 卡通动漫（萌宠手账 / 波普漫画）」双流派全套切换**，提供 **Universal 2（Apple Silicon + Intel）** 双架构原生通用安装包。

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
    "name": f"浮笺 FuJian {tag} — 所见即所得 Markdown 图文编辑 & 应用内一键热更新（Apple Silicon + Intel）",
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
