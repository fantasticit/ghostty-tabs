<div align="center">
  <img src="images/icons/icon_128@2x.png" alt="Ghostty Tabs" width="96" height="96">
  <h1>Ghostty Tabs</h1>
  <p><strong>每个项目，都有清晰的位置。</strong></p>
  <p>为多项目开发与 AI 编程工作流打造的 macOS 终端。<br>以 Ghostty 为基础，用垂直标签组织会话，让项目、分支和运行状态始终可见。</p>
  <p>
    <a href="https://github.com/fantasticit/ghostty-tabs/releases/latest">下载 macOS 安装包</a> ·
    <a href="#核心体验">核心体验</a> ·
    <a href="#开始使用">开始使用</a> ·
    <a href="#快捷操作">快捷操作</a> ·
    <a href="#配置">配置</a> ·
    <a href="#构建与开发">构建与开发</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/platform-macOS-111827" alt="Platform: macOS">
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-2563eb" alt="License: MIT"></a>
    <img src="https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-64748b" alt="UI: SwiftUI and AppKit">
  </p>
</div>

---

同时维护几个仓库、运行开发服务，再开一个 AI 编程会话，终端很快就会变成一排难以辨认的标签。Ghostty Tabs 把会话放进侧边栏：项目名称、工作目录、Git 分支和运行提示集中呈现，切换之前就能找到目标。

保留熟悉的 shell、命令行工具、分屏和 Ghostty 配置，在日常工作流里获得更清楚的会话导航。

## 核心体验

### 看得清的项目侧边栏

每个标签展示标题与当前工作目录；处于 Git 仓库时，补充显示分支名称与未提交改动标记 `*`。由 shell 输出的路径标题会转换成目录名称，程序设置的标题与手动命名则保留原意。

侧边栏宽度支持拖动调整，也可以随时隐藏。显示状态与宽度保存在本机，下次使用继续沿用。

### 适合长时间并行工作的会话管理

开发服务、测试任务和 AI 编程会话可以分别占用标签。`Running` 提示帮助识别可能仍有前台任务的会话；它基于终端标题和进程状态判断，适合作为导航提示。

支持拖拽调整标签顺序，也可以通过右键菜单重命名、上移、下移和关闭。关闭仍有任务的会话时，沿用 Ghostty 的关闭确认行为。

### 原生窗口、分屏与全屏

侧边栏集成新建标签入口与窗口控制，终端区域采用隐藏标题栏布局。标签继续使用 macOS 原生窗口标签机制，分屏由 Ghostty 的终端布局承载。

全屏切换标签后恢复终端焦点，关闭操作会定位当前选中的终端，减少多标签、多分屏场景下的操作歧义。

### 从终端输出直接进入下一步

按住 **⌘ 并单击**，打开识别到的网址、文件路径或 OSC 8 超链接。即使终端程序启用了鼠标捕获，Command 点击仍可用于打开链接；普通鼠标操作继续交给终端程序。

相对路径根据终端报告的工作目录解析，文件和目录交由系统默认应用打开。按下链接后拖离原单元格会取消打开，避免选择或拖动时误触。

### 延续 Ghostty 的终端基础

共享 Ghostty 的 Zig 终端核心，以及 macOS 的 Metal 渲染、字体处理、shell 集成和配置体系。已有的主题、字体和快捷键配置可以继续使用；此分支主要改变 macOS 会话导航与相关交互。

## 开始使用

### 下载与安装

**[下载 Ghostty Tabs v0.1.0 · macOS Apple Silicon（DMG）](https://github.com/fantasticit/ghostty-tabs/releases/download/v0.1.0/Ghostty-Tabs-0.1.0-macos-arm64.dmg)**

[查看最新版本与发行说明](https://github.com/fantasticit/ghostty-tabs/releases/latest) · [SHA-256 校验文件](https://github.com/fantasticit/ghostty-tabs/releases/download/v0.1.0/SHA256SUMS.txt)

- **架构：** Apple Silicon（M 系列芯片，arm64）。此安装包不支持 Intel Mac。
- **系统：** 构建最低目标为 macOS 13；当前安装包在维护者的 macOS 27 / Apple Silicon 环境验证，旧系统兼容性尚未逐版本实测。
- **签名：** 使用本机代码签名，尚未使用 Apple Developer ID 签名或通过 Apple 公证。首次打开时，macOS 可能提示无法验证开发者；确认从本仓库下载并核对校验值后，可按系统提示在「系统设置 → 隐私与安全性」中选择「仍要打开」。无需关闭系统安全检查。

1. 下载并打开 DMG，将 **Ghostty Tabs.app** 拖入 **Applications**。
2. 从 Applications 启动应用，新建标签并进入自己的项目目录。
3. 通过侧边栏切换项目，按需重命名、调整顺序或创建分屏。
4. 在输出中的网址或文件路径上使用 `⌘ + 单击`。

更新前先结束或保存终端中的任务，再退出应用、替换安装副本并重新打开。应用标识为 `com.custw.ghostty-tabs`；配置文件和侧边栏偏好保存在安装包之外。

### 校验下载

将 DMG 与 `SHA256SUMS.txt` 下载到同一个目录，在终端进入该目录后执行：

```sh
shasum -a 256 -c SHA256SUMS.txt
```

确认输出为 `OK`。校验值用于核对文件完整性，不替代 Apple 的分发签名与公证。

### 从源码构建

构建步骤见下方 [构建与开发](#构建与开发)。侧边栏增强面向 macOS；仓库保留上游其他平台源码，尚未对这些平台提供 Ghostty Tabs 的产品验收或安装包。

## 快捷操作

| 操作                   | 使用方式                                                            |
| ---------------------- | ------------------------------------------------------------------- |
| 新建标签               | 侧边栏顶部 `+`；默认 `⌘ T`                                          |
| 切换标签               | 点击侧边栏；`Control Tab` / `Control Shift Tab` 切换下一个 / 上一个 |
| 调整顺序               | 拖拽标签，或右键选择 `Move Up` / `Move Down`                        |
| 重命名标签             | 右键标签 → `Rename…`                                                |
| 关闭标签               | 悬停后点击 `×`，或右键 → `Close`                                    |
| 显示 / 隐藏侧边栏      | `Control ⌘ S`，或菜单 `Toggle Sidebar`                              |
| 调整侧边栏宽度         | 拖动侧边栏右侧边缘                                                  |
| 打开网址、路径或超链接 | `⌘ + 单击`                                                          |

Ghostty 的默认快捷键可能被个人配置覆盖；以应用菜单和自己的配置为准。关闭当前分屏与关闭整个标签是两个独立操作，可分别设置快捷键。

## 配置

Ghostty Tabs 沿用 Ghostty 的配置文件位置与语法。例如，编辑 `~/.config/ghostty/config`：

```ini
font-family = JetBrains Mono
font-size = 14

# 为经常使用的动作指定快捷键。
keybind = cmd+shift+r=prompt_tab_title
keybind = cmd+alt+shift+r=prompt_surface_title
```

字体需要预先安装在系统中。使用其他 Ghostty 安装副本时，请留意它们可能读取同一份配置；侧边栏的显示状态与宽度则通过 Ghostty Tabs 自己的应用偏好保存。

此分支固定使用隐藏标题栏，将窗口控制放入侧边栏；`macos-titlebar-style` 不改变这一布局。

配置字段与终端功能说明可以参考 [Ghostty 官方文档](https://ghostty.org/docs)。本仓库基于下方列出的上游版本，更新的官方文档可能包含尚未引入的选项。

## 构建与开发

### 使用完整 Xcode

准备 Zig **0.15.2**、Nushell，以及包含 macOS SDK 和 Metal Toolchain 的 **Xcode 26**。更多依赖与 SDK 说明见 [HACKING.md](HACKING.md)。

```sh
git clone https://github.com/fantasticit/ghostty-tabs.git
cd ghostty-tabs

# 构建 macOS 原生架构的核心库。
zig build -Demit-macos-app=false \
  -Demit-xcframework=true \
  -Dxcframework-target=native \
  -Doptimize=ReleaseFast

# 构建原生 macOS 界面。
macos/build.nu --configuration ReleaseLocal
```

Xcode 工程沿用上游产物名称，输出为 `macos/build/ReleaseLocal/Ghostty.app`。侧边栏源码位于 `macos/Sources/Features/Sidebar/`。若要生成独立名称、应用标识与本机签名的安装副本，阅读下方本地打包说明。

### 仅使用 Command Line Tools 的本地打包

仓库附带 `macos/build-noxcode.sh` 与 `macos/sign-local.sh`，用于已准备好核心库、SDK、Sparkle 框架和兼容应用资源的维护环境。脚本面向 Apple Silicon，当前固定使用 macOS 26.5 SDK，并复用同版本应用的 nib 与资源；它不是通用的零依赖安装器。

默认产物为 `~/.local/share/ghostty-build/Ghostty Tabs.app`，已有产物不会被直接覆盖。环境准备、输出路径、签名身份与权限迁移说明见 [本地构建指南](macos/TABS-BUILD.md)。

### 验证

```sh
zig build test -Dtest-filter='Command opens links' -Demit-macos-app=false
zig build test -Dtest-filter='url regex' -Demit-macos-app=false

# 需要完整 Xcode。
macos/build.nu --action test
```

修改 Swift 代码后使用 SwiftLint；修改 Zig 代码后使用 `zig fmt`。首次构建测试依赖可能耗时较长。

## 常见问题

**为什么没有出现目录或 Git 分支？**

工作目录依赖 shell 集成或终端程序报告的信息。目录尚未上报、目录不是 Git 仓库，或系统无法运行 Git 时，相应信息不会显示。Git 状态在后台定期刷新，文件变化不一定立即反映在侧边栏。

**`Running` 表示 AI 任务的准确执行状态吗？**

它是终端会话的运行提示，根据标题与进程状态推断，不连接 AI 服务，也不提供任务进度、成功率或计费状态。

**文件路径为什么打不开？**

确认使用了 `⌘ + 单击`，路径真实存在，并且系统为该文件类型设置了默认打开应用。相对路径还需要终端提供正确的工作目录。远端 SSH 主机上的文件路径不会自动下载到本机。

**更新后为什么仍是旧行为？**

已经运行的进程仍使用旧代码。结束或保存当前任务后，完全退出 Ghostty Tabs，再启动更新后的安装副本。

**屏幕访问授权为什么需要重新设置？**

从临时签名迁移、签名身份变化或安装位置变化，都可能影响 macOS 的隐私授权。本地打包脚本会复用专用签名资料；请保留签名目录。首次迁移可能需要在系统设置中重新授权。该签名用于本机开发，不等同于 Apple Developer ID 签名或公证。

**是否自动更新？**

Ghostty Tabs 已停用上游自动更新入口，避免被官方 Ghostty 包替换。目前从 [GitHub Releases](https://github.com/fantasticit/ghostty-tabs/releases/latest) 下载新版本并手动替换应用，也可以自行构建更新。

## 反馈与参与

请在 [本仓库 Issues](https://github.com/fantasticit/ghostty-tabs/issues) 反馈 Ghostty Tabs 的侧边栏、标签和链接交互问题，并提供系统版本、构建来源、复现步骤与预期行为。分享日志或截图前，请移除令牌、私有路径和其他敏感信息。

涉及上游终端行为的问题，建议先核对相同版本的官方 Ghostty。上游贡献流程与开发背景分别见 [CONTRIBUTING.md](CONTRIBUTING.md) 和 [HACKING.md](HACKING.md)；其中面向 `ghostty-org/ghostty` 的组织流程不代表本分支已经配置相同的基础设施。

## 来源与许可

Ghostty Tabs 是独立维护的 Ghostty 衍生项目，与官方 Ghostty 的发行和支持渠道分开。当前源码基线为 **Ghostty 1.3.1**，上游提交 [`332b2aefc6e72d363aa93ab6ecfc86eeeeb5ed28`](https://github.com/ghostty-org/ghostty/commit/332b2aefc6e72d363aa93ab6ecfc86eeeeb5ed28)。

感谢 [Mitchell Hashimoto 与 Ghostty 贡献者](https://github.com/ghostty-org/ghostty)。终端核心、原生平台基础与本页沿用的应用图标来自上游项目。

本项目遵循 [MIT License](LICENSE)。第三方组件、字体和资源保留各自的许可与版权说明。
