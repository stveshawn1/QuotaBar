<div align="center">

<img src="docs/assets/QuotaBar.png" width="104" alt="QuotaBar 图标" />
<h1>QuotaBar</h1>

<p><strong>多个 App，一眼看完。</strong><br />
在 Mac 上查看 AI 编程任务进度和剩余额度，点击应用名就能回去审查结果。</p>

<p><a href="README.md">English</a> · 简体中文</p>

<a href="https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/docs/media/QuotaBar-zh-CN.mp4"><img src="docs/media/QuotaBar-zh-CN.jpg" width="330" alt="观看 30 秒中文演示，了解如何查看任务、额度和切换应用" /></a>

<p><a href="https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/docs/media/QuotaBar-zh-CN.mp4"><strong>▶ 中文演示 · 30 秒</strong></a> · <a href="https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/docs/media/QuotaBar-en.mp4">English video</a></p>

</div>

视频使用示例数据和应用切换动画。Claude 额度来自可选的 CodexBar 快照。

## 怎么用

- **看进度**　蓝色数字表示运行中的任务，绿色对勾表示已完成。鼠标悬停在数字上就能看到任务名。详情里的 Unread 表示结果还没读。
- **审查结果**　点击 Codex 或 AGY 名称，回到对应的桌面应用。切换应用后可自行选择会话。
- **查额度**　默认显示每周剩余额度。右键勾选 **Show 5h alongside Weekly** 可加上 5 小时额度。点击右侧下箭头展开重置时间和用量。
- **换宠物**　在 **Pet** 菜单选择已安装的宠物，或选 **Default (QuotaBar)** 恢复 Q。卡片上的猫脸按钮可在上次选中的宠物和 Q 之间一键切换。

![悬浮条与任务详情](docs/assets/screenshot-pill.png)

## 安装

适用于 macOS 14 及以上版本，支持 Apple 芯片和 Intel Mac。若尚未安装 Apple 命令行工具，请先运行 `xcode-select --install`。

```bash
git clone https://github.com/stveshawn1/QuotaBar.git
cd QuotaBar
./build.sh --install --run
```

## 数据来源

QuotaBar 在本机读取任务和用量数据。Codex 与 Antigravity 支持直接读取额度。Claude Code、Cursor、Grok Build 和 DeepSeek Harness 也支持任务监控。没有额度数据时仍可显示任务。

要查看 Claude 等更多服务的额度，可安装 [CodexBar](https://github.com/steipete/CodexBar)，并在 QuotaBar 中启用 **Use CodexBar Optional Shortcut**。可用数据取决于本地快照。

[数据来源详表](README.md#dependencies-and-data-sources) · [架构](docs/ARCHITECTURE.md) · [MIT 许可证](LICENSE)
