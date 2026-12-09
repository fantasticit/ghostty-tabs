# Ghostty Tabs 本机构建

仅有 Command Line Tools 的维护环境可使用 `build-noxcode.sh` 构建 Swift 可执行文件，沿用已安装应用的 nib、资源和框架。需要预先构建 `GhosttyKit.xcframework`。有完整 Xcode 的环境仍使用 `build.nu`。

```sh
zsh macos/build-noxcode.sh
```

默认输出 `~/.local/share/ghostty-build/Ghostty Tabs.app`，不会覆盖运行中的应用或已有输出。可用 `GHOSTTY_APP_PATH` 指定另一个输出位置；`GHOSTTY_RESOURCE_APP` 指定资源来源。默认先查找 `/Applications/Ghostty.app`，不存在时使用 `/Applications/Ghostty Tabs.app`。

## 屏幕访问权限

旧脚本使用 `codesign --sign -`，已安装版本的 designated requirement 仅包含二进制 cdhash。重新编译会改变该身份，可能导致 macOS 无法沿用原来的隐私授权。

新脚本调用 `sign-local.sh`，首次生成仅用于本机的代码签名证书和专用钥匙串，之后复用。应用身份同时绑定 `com.custw.ghostty-tabs` 和该证书指纹。不会添加系统信任根，也不会将签名要求放宽为仅检查 bundle ID。这不是面向外部分发的 Developer ID 签名。

签名资料保存在 `~/Library/Application Support/Ghostty Tabs/signing/`，目录权限为 700，文件仅当前用户可访问。请保留并备份这个目录，不要提交到仓库；丢失证书或私钥后，旧授权不能靠重新生成同名证书恢复。可通过 `GHOSTTY_SIGNING_DIR` 指定持久化位置。

从旧临时签名迁移后，需要退出旧应用、替换应用并重新打开，在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」中重新授权一次。后续版本必须沿用相同 bundle ID、签名资料和安装位置。

签名验证和两个构建的身份一致性只能验证代码身份稳定；实际屏幕访问与更新后授权保留，仍需在用户授权后实测，不能用签名检查代替。

## 本次关闭标签修复与验证

关闭菜单显式解析标签组当前选中的终端窗口；侧边栏切换标签时恢复终端 responder。沿用配置中的快捷键，以及原有关闭确认和分屏关闭行为。

使用独立 bundle ID 的测试应用验证了原生全屏下的侧边栏切换后关闭选中标签、运行任务时确认关闭、取消后再次关闭，以及只关闭当前分屏。旧版的间歇性无响应未稳定复现，以上是针对目标选择与焦点路径的修复，不能视为已覆盖所有原始触发条件。

Swift 编译、`codesign --verify --deep --strict`、不同二进制构建之间的签名要求互相验证均通过。修改的 Swift 文件使用 SwiftLint 严格检查；仅安装 Command Line Tools 时可用以下方式定位 SourceKit：

```sh
DYLD_FRAMEWORK_PATH=/Library/Developer/CommandLineTools/usr/lib swiftlint lint --strict \
  macos/Sources/App/macOS/AppDelegate.swift macos/Sources/Features/Sidebar/TabSidebar.swift
```

## 链接与文件路径打开修复

使用 `⌘ + 单击` 打开终端中的网址、OSC 8 超链接和文件路径。启用鼠标捕获的终端程序中也支持此操作；普通点击继续交给终端程序。切换标签或分屏后首次 Command 点击不再被焦点处理吞掉，按钮事件会同步实际鼠标位置。Command 点击链接后拖出原单元格会取消打开，整次手势不向终端程序发送鼠标按钮或拖动报告。

验证覆盖：核心库实际终端进程开启 SGR 鼠标捕获后，HTTPS、绝对/相对路径和 OSC 8 均产生正确的打开动作；同坐标修改 Command 状态仍可识别；拖出再移回取消打开，普通点击仍产生终端鼠标报告。另以独立 bundle ID 的应用进行界面实测：Command 点击带空格的本地目录在 Finder 打开对应文件夹，HTTPS 点击在默认浏览器打开并加载目标页面。SwiftLint 严格检查、Swift 应用构建和代码签名验证通过。更新已安装的应用时，应先保留旧版备份；已经运行的进程仍使用旧代码，结束任务并重启应用后生效。

## 发布安装包

发布版本与上游核心版本分别管理。使用 `GHOSTTY_APP_VERSION` 与 `GHOSTTY_APP_BUILD_NUMBER` 显式设置应用版本；构建脚本同时将当前完整 Git 提交号写入 `GhosttyTabsSourceCommit`。这些字段在签名前写入，不修改已签名的产物。

```sh
GHOSTTY_APP_VERSION=0.1.0 GHOSTTY_APP_BUILD_NUMBER=1 \
  GHOSTTY_APP_PATH="$HOME/.local/share/ghostty-build/releases/v0.1.0/Ghostty Tabs.app" \
  zsh macos/build-noxcode.sh
```

DMG 应包含应用副本、指向 `/Applications` 的安装快捷方式、中文安装说明、MIT 许可与第三方许可信息。将 SHA-256 校验文件作为独立 Release 附件上传。发布前挂载只读 DMG，核对应用版本、架构、完整提交号与签名，并从挂载后的应用验证启动。发布说明应明确架构、最低构建目标、实际测试系统，以及 Developer ID 签名和公证状态。

本机签名资料只保存在维护者机器中，不能加入安装包或上传到 Release。
