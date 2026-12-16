# 浮笺 · FuJian

> 浮生半日，一笺山水。藏于屏侧，触之即展。

一个运行在 macOS 上的**宣纸水墨山水风**贴边便笺工具（SwiftUI + AppKit 原生构建，零第三方依赖，附带本地 Agent Skill 与 CLI）。

## 核心特性

1. **宣纸水墨 · 墨分五色视觉体系**：
   - 摒弃残破位图字体与高饱和艳俗彩纸，采用 macOS 原生高清 **「宋标苹文」** 排版（标题与印章用 `Songti SC`，正文用 `PingFang SC`，亦支持切换全苹方、全雅宋、行楷手书）。
   - 内置 **「溪山墨韵（默认生宣水墨）」「烟雨江南（湿宣青黛）」「夜雨潇湘（端砚寒江暗夜，零俗金）」** 三套山水画境，配有三层远山云雾与寒江扁舟矢量水墨背景、乌丝栏双线书角、毛笔浓淡收锋顶带与西泠朱砂闲章。
2. **贴边「宣纸题签耳」防遗漏**：
   - 收在屏幕四边时默认露出如古画册页书口的**宣纸题签耳**（分类单字方印 + 简略题名 + 逾时朱砂点），点击单枚题签直达对应分类卷宗；亦可切换为紧凑**「墨章扣」**或极简**「水墨细锋」**。
3. **显式分类卷宗（TagGroup）**：
   - 预置 **「案头」「待办」「灵感」「拾遗」** 四卷及 **「全卷」「已毕」** 视图，支持自定义新建、排序与删除卷宗；未打标签的随手记自动归入「拾遗」卷，支持拖拽卡片到顶栏卷宗标签快速换卷。
4. **一键落印「已毕」**：
   - 便笺卡片右上角配备一键完结开关，单击即盖上朱砂 **「已毕」** 闲章并自动沉底弱化，支持一键隐去或清理已毕事项。
5. **独立「偏好规制」设置窗口（`⌘,`）**：
   - 可视化配置贴边四方位置与偏移比例、锁定位置防误拖、多显示器跟随策略、悬停防误触延迟（`60~800ms`）、全屏应用自动隐匿及自定义全局快捷键录制。

## 构建与验证

环境要求：macOS 14+，Swift 6 工具链。

```bash
# 运行核心层与界面层单元测试
swift test

# 运行 CLI 集成测试
python3 -m unittest discover -s scripts -p 'test_*.py'

# 构建并签名完整应用包 dist/浮笺.app（含 fujian-cli 与 Skill）
./scripts/build-app.sh release

# 启动应用
open "dist/浮笺.app"
```

使用独立临时数据预览（不影响真实便笺）：

```bash
FUJIAN_DATA_FILE=/tmp/fujian-demo/notes.json \
FUJIAN_DEMO=1 \
"dist/浮笺.app/Contents/MacOS/FuJian"
```

## 本地数据位置

- 便笺与卷宗：`~/Library/Application Support/FuJian/notes.json`、`groups.json`
- 偏好规制：`UserDefaults` (`com.songtg.fujian` / `FuJian.*.v1`)
- CLI 与 Skill：`浮笺.app/Contents/MacOS/fujian-cli`、`浮笺.app/Contents/Resources/Skills/fujian/SKILL.md`
