<div align="center">

<img src="docs/assets/QuotaBar.png" width="104" alt="QuotaBar 图标" />
<h1>QuotaBar</h1>

<p><strong>多个 App，一眼看完。</strong><br />
在 Mac 上查看 AI 编程任务进度和剩余额度，点击应用名就能回去审查结果。</p>

<p><a href="README.md">English</a> · 简体中文</p>

https://github.com/user-attachments/assets/699b1d6c-7092-4baf-9ba8-c28d7dae516f

<p><strong>30 秒中文演示</strong> · <a href="README.md">English demo</a> · <a href="https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/docs/media/QuotaBar-zh-CN.mp4">下载原片</a></p>

</div>

视频使用示例数据和应用切换动画。Claude 额度来自可选的 CodexBar 快照。

## 怎么用

- **看进度**　蓝色数字表示运行中的任务，绿色对勾表示已完成。鼠标悬停在数字上就能看到任务名。详情里的 Unread 表示结果还没读。
- **审查结果**　点击 Codex、AGY、Claude、Cursor、Grok、DeepSeek 等应用名，直接切回对应的桌面应用。切换应用后可自行选择会话。
- **查额度**　默认显示每周剩余额度。右键勾选 **Show 5h alongside Weekly** 可加上 5 小时额度。点击右侧下箭头展开重置时间和用量。
- **换宠物**　在 **Pet** 菜单选择已安装的宠物，或选 **Default (QuotaBar)** 恢复 Q。卡片上的猫脸按钮可在上次选中的宠物和 Q 之间一键切换。

![悬浮条与任务详情](docs/assets/screenshot-pill.png)

## 安装

适用于 **macOS 14 及以上版本**，提供 Apple 芯片与 Intel 通用包（Universal），**无需安装 Xcode 或手动编译**。

### 方式一：一行命令直接安装（推荐）

自动下载最新 GitHub Release 通用包、校验 SHA-256、安装到 `/Applications/QuotaBar.app` 并启动：

```bash
curl -fsSL https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/scripts/install.sh | bash
```

### 方式二：直接交给 AI Agent 安装

把下面这句话发给你的 Codex、Claude Code、Antigravity 或 Cursor：

```text
查看 https://github.com/stveshawn1/QuotaBar 的 scripts/install.sh，帮我下载最新 Universal Release 并安装启动 QuotaBar 到 /Applications/QuotaBar.app。
```

### 方式三：手动下载压缩包

前往 [GitHub Releases](https://github.com/stveshawn1/QuotaBar/releases/latest) 下载 `QuotaBar-<版本>-macos-universal.zip`，解压后拖入「应用程序（`/Applications`）」。

> **首次打开说明**：当前开源版本采用本地自签名，尚未购买 Apple 公证。通过浏览器下载压缩包首次打开若被 macOS Gatekeeper 拦截，可在「系统设置 → 隐私与安全性」点「仍要打开」，或在终端运行：
> ```bash
> xattr -dr com.apple.quarantine /Applications/QuotaBar.app && open -a QuotaBar
> ```
> （使用方式一 `curl` 命令安装不会触发浏览器隔离拦截。）

### 方式四：从源码本地编译

如希望自行编译（需先安装 Apple 命令行工具 `xcode-select --install`）：

```bash
git clone https://github.com/stveshawn1/QuotaBar.git
cd QuotaBar
./build.sh --install --run
```

## 数据来源

QuotaBar 在本机读取任务和用量数据。Codex 与 Antigravity 支持直接读取额度。Claude Code、Cursor、Grok Build 和 DeepSeek Harness 也支持任务监控。没有额度数据时仍可显示任务。

要查看 Claude 等更多服务的额度，可安装 [CodexBar](https://github.com/steipete/CodexBar)，并在 QuotaBar 中启用 **Use CodexBar Optional Shortcut**。可用数据取决于本地快照。

[数据来源详表](README.md#dependencies-and-data-sources) · [架构](docs/ARCHITECTURE.md) · [MIT 许可证](LICENSE)
