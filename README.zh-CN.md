<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/hero-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/hero-light.svg" />
  <img alt="AgentHUD" src="docs/assets/hero-dark.svg" width="880" />
</picture>

<br />

<p>
  <a href="https://github.com/stveshawn1/AgentHUD/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/stveshawn1/AgentHUD/ci.yml?style=flat-square&label=CI" alt="CI" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B%20(Universal)-111827?style=flat-square" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-纯原生零依赖-F05138?style=flat-square" alt="Pure Swift" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-10b981?style=flat-square" alt="License: MIT" /></a>
</p>

<p>
  <a href="#快速开始">快速开始</a> ·
  <a href="#依赖与维护设计">依赖设计</a> ·
  <a href="#架构总览">架构总览</a> ·
  <a href="README.md">English</a>
</p>

</div>

## 解决什么问题

菜单栏额度插件藏在顶部一个小图标后面，每次都要点开再切标签；macOS 桌面小组件只要窗口最大化或全屏就会被挡住。同时用 OpenAI Codex 和 Google Antigravity 干活时，想随时一眼看清 5 小时/周剩余额度、以及后台任务是不是跑完了，一直没有顺手的常驻视图。

AgentHUD 是一个纯原生 Swift 编写的 macOS 置顶悬浮窗：不抢打字焦点、支持全屏应用上方常驻、自带毛玻璃极简胶囊条与详细卡片双形态、悬停状态徽章在独立浮层展示活跃与未读任务详情，点击对应工具直接唤起目标 App。

## 核心能力

- **真正置顶、不抢焦点**：基于原生 `NSPanel` 实现，支持全桌面跟随、全屏应用上方置顶、记住上次拖拽位置、3 档透明度与一键开机自启。
- **双形态切换**：默认极窄横排胶囊条不挡视野；点击箭头可展开紧凑卡片查看细进度条、重置倒计时与 30 天用量估算。
- **100% 独立直连数据源**：直接只读本机 `agy usage --json`、`~/.codex/sessions/*.jsonl`、`~/.codex/state_5.sqlite` 以及 `~/.gemini/antigravity/conversation_summaries.db`，不装任何第三方监控软件也能开箱使用。
- **CodexBar 可选快捷补充**：如果本机已安装 [CodexBar](https://github.com/steipete/CodexBar)，可在菜单中开启快捷读取其本地 `widget-snapshot.json`，补充 Claude / Cursor / Copilot / Gemini / DeepSeek / Kimi 等更多平台与 30 天美元估算；关闭即可彻底独立运行。
- **独立悬浮层任务预览**：每 2 秒只读轮询本地任务状态，自动捕捉「运行中 → 已完成未读」切换。鼠标悬停到蓝色「运行中」或绿色「未读」徽章时，在卡片侧边或胶囊条下方弹出独立浮层，主 HUD 尺寸纹丝不动。
- **可选桌面宠物（随时一键关闭）**：只读加载 `~/.codex/pets/` 下的 8x9 精灵图（不修改 `ChatGPT.app` 任何签名文件），卡片顶栏爪印按钮、右键菜单和状态栏均可随时开关。

## 快速开始

需要 macOS 14+ 以及 Xcode Command Line Tools（`xcode-select --install`），无任何第三方包依赖。

```bash
git clone https://github.com/stveshawn1/AgentHUD.git
cd AgentHUD
./build.sh --install --run
```

也可以直接使用 `make`：

```bash
make test         # 编译并运行单元测试
make run          # 编译、安装到 /Applications/AgentHUD.app 并启动
make release-zip  # 构建 Universal (arm64 + x86_64) 发布压缩包与 SHA256
make uninstall    # 彻底卸载应用与开机自启项
```

### 让 AI Agent 自动安装或扩展

把下面这句直接发给 Antigravity、Codex 或 Claude Code：

```text
请阅读仓库里的 AGENTS.md，先运行 ./scripts/test.sh 验证，然后执行 ./build.sh --install --run 编译安装 AgentHUD。
```

## 依赖与维护设计

项目通过 `QuotaDataSource` 与 `TaskDataSource` 协议把展示层和底层采集完全隔离开，方便长期维护和面向其他用户分发：

| 运行模式 | 前置条件 | 获得的能力 |
| :--- | :--- | :--- |
| **独立直连（默认即可工作）** | 本机有 `agy` CLI 或 `~/.codex/` 本地记录 | Codex & Antigravity 额度、2 秒实时运行中/未读任务监测、点击唤起 App |
| **CodexBar 快捷数据（可选开关）** | 本机安装了 CodexBar（`brew install --cask codexbar`） | 补充 Claude / Cursor / Copilot / DeepSeek / Kimi 等多平台额度与 30 天美元花费估算 |
| **桌面宠物（可选开关）** | 本机 `~/.codex/pets/` 有宠物皮肤 | 随运行中、悬停打招呼、点击跳跃、低额度警报切换动画；无皮肤时自动降级 |

### 诚实说明边界

- **纯本地只读**：不上传任何凭证或遥测数据，所有外部 SQLite 均以 `SQLITE_OPEN_READONLY` 只读打开，不修改任何外部软件。
- **统一状态预览**：悬停状态徽章只展示清爽的任务状态列表并提供「标为已读」，不触碰剪贴板，保证不同平台体验一致。

## 架构总览

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/architecture-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/architecture-light.svg" />
  <img alt="AgentHUD Architecture" src="docs/assets/architecture-dark.svg" width="880" />
</picture>
</div>

详细的模块职责与扩展方式请见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 许可与致谢

本项目基于 [MIT License](LICENSE) 开源，第三方图标归属与声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
