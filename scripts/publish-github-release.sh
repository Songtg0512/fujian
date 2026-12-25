#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OWNER="Songtg0512"
REPO="fujian"
TAG="${1:-v1.3.0}"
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

### v1.3.0 核心更新
- **Markdown 图文混排与本地图片附件**：
  - 编辑器完整保留并实时高亮 Markdown 语法（`#` 标题、`**加粗**`、`` `行内代码` ``、代码块、`> 引用`、`- [ ]` 待办清单、列表）；
  - 新增一键 **「预览 / 编辑」** 切换：支持多主题排版渲染、预览态直接勾选 `- [ ]` 待办项（自动同步正文）、代码块独立复制与自由文本划选；
  - 支持 **`⌘V` 直接粘贴剪贴板截图/图片**、**拖拽图片入笺** 与顶栏 **「插图」** 选择本地图片，离线保存于本地 `attachments/` 目录，支持缩略图管理、一键复制图片与查看原图。
- **编辑与归卷一步直达**：
  - 顶栏与总览卡片右键菜单新增 **一键「复制」**（带 `✓ 已复制` 状态反馈，纯图便笺直接复制图片）；
  - 选卷操作由两步下拉改为顶栏下方 **一排直选卷宗标签栏**（`归卷 / 分类 / 分镜`），一键点击即可切换；
  - 彻底解耦正文划选与窗口拖拽：编辑纸面（含底部留白自下而上拉选）100% 归属原生文字划选，窗口拖动收口至顶部把手、顶栏与底栏。
- **菜单栏左键直达历史总览**：
  - **左键单击**菜单栏「浮笺」图标（或从启动台重新打开应用）直接展开全局总览画匣并同步展示在办与历史已毕记录；**右键单击**（或 `⌃ + 左键`）打开快捷控制面板。
- **提醒择时器与全界面交互细节打磨**：
  - 精简择时器顶部冗余预设行与底部重复刻度，修复下拉点选分钟槽位后 `+ / -` 微调按钮偶发不响应的问题，并补齐日历与按钮的手型指针及悬浮高亮；
  - 修复单笺悬停卡未完成时误显 `✓ 已毕` 的状态标识（统一改为 `☐ 完结 / ☐ 搞定`），去除总览已完成卡片右上角重复的 `已毕` 胶囊（仅保留右下篆刻闲章）；
  - 逾期标识 `已逾时` 升级为主题化胶囊标签，统一总览顶栏四枚按钮为 `30pt` 标准高度；
  - 修复卡通动漫主题下贴边悬停提示文案，并将动漫贴边底部 `匣 / ＋` 按钮放大至 `26×26pt`。

### v1.2.0 重点特性回顾
- **「宋韵水墨 ⇄ 卡通动漫（萌宠手账 / 波普漫画）」双流派全套切换**，支持键盘直输与可视化矩阵点选提醒时刻，以及 **Universal 2（Apple Silicon + Intel）** 双架构原生通用构建。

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
    "name": f"浮笺 FuJian {tag} — Markdown 图文便笺 & 交互体验全面打磨（Apple Silicon + Intel）",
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
