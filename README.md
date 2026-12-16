# gemini-mac-cli

**[下载 Mac 启动器 ↓](https://github.com/Morton-Wu-PM/gemini-mac-cli/releases/latest/download/Gemini-Mac-CLI-arm64.zip)**　Apple Silicon · macOS 15+ · [版本与校验文件](https://github.com/Morton-Wu-PM/gemini-mac-cli/releases/latest)

在终端调用已登录的 **Gemini Mac 客户端**，或把它接到 **Antigravity 原窗口或独立窗口**。支持后台提问、管道输入、模型与思考等级切换，以及由 Antigravity 执行的文件读写和终端命令。

```text
终端 ────────────────────────────┐
                                ↓
Antigravity → 本机网关 → gemini-mac-cli → Gemini Mac → Google
```

这是非官方的 macOS 自动化工具。无需 Chrome、Magpie 或 Google API Key。Gemini 进程仍需运行，可以隐藏窗口。请求使用当前登录的 Gemini 账号，本工具无法转移、查询或保证会员额度的扣减方式。

> **隐私与权限**　提示、历史对话、读到的代码和命令输出可能发给 Google。临时对话也会发送数据。请勿提交密钥、个人信息或未经授权的代码。首次试用建议使用示例项目，并保留 Antigravity 的 **Request Review**。

## 使用已有的 Antigravity 项目和历史（启动器 1.2.0 起）

1. 登录 Gemini Mac 并保留空闲主窗口。原窗口模式需要 macOS「终端」已有辅助功能权限。先保存工作，等 Antigravity 当前任务完成。
2. 打开 Gemini Mac CLI，在「原窗口」点 **Gemini Mac（终端）**，确认重启。若 Antigravity 另行询问，选择 Quit。保留终端窗口，看到「Antigravity 已连接 Gemini Mac 网关」后再提问。
3. 点 **恢复默认渠道**，或用 ⌘Q 完全退出后直接打开 Antigravity，可恢复原来的模型菜单。若有多个实例，请先分别退出。

原窗口使用原有的项目、会话和权限设置。继续旧会话时，相关上下文可能发送给 Gemini Mac。当前进程的模型请求统一走本机网关，不能在同一下拉菜单里按模型切换官方和本机渠道。网关仅监听回环地址，每次启动随机分配端口和密钥，通过进程环境传入，不写入原有配置。此方式在 Antigravity 2.41.1 上测试，客户端升级可能影响兼容性。希望与日常工作分开时，可继续使用下方的独立窗口。

## 快速开始

下载上面的 ZIP 即可，内置 CLI 和 Node.js，无需输入命令、安装 Git 或编译代码。

1. **准备客户端。** 安装 [Gemini Mac](https://gemini.google/desktop/) 和 [Antigravity 桌面版](https://antigravity.google/download)，将 Antigravity 放在「应用程序」。登录 Gemini，使用简体中文，保留一个空闲主窗口。可以按 ⌘H 隐藏。
2. **选择一种启动方式。** 解压 ZIP，把 **Gemini Mac CLI.app** 拖到「应用程序」后打开。
   - **已信任并授权 macOS「终端」**　点「独立窗口（终端）」（旧版为「用终端启动」），保持弹出的终端窗口运行，可最小化。此模式无需给启动器单独授权。终端权限覆盖它运行的其他脚本，仅在已信任终端时使用。
   - **只授权启动器**　点「去授权」，在「系统设置 → 隐私与安全性 → 辅助功能」中允许 **Gemini Mac CLI**。返回点「重新检查」，再点「独立窗口」（旧版为「启动 Antigravity」），保持启动器运行。
3. **测试连接。** 在新窗口选择[模型和思考等级](#选择模型和思考等级)，发送「只回复 OK」。收到回复后，再[试跑编程任务](#试跑一个可验证的编程任务)。退出独立 Antigravity 后，网关会自动停止。

> **首次打开**　应用采用本地签名，尚无 Apple Developer ID 签名和公证。若 macOS 拦截，请先核对下载来源和同版本 SHA256SUMS。仅在信任应用时，在「系统设置 → 隐私与安全性」中为该应用选择「仍要打开」。无需关闭系统安全检查。

**从源码版切换**　先退出旧版网关，避免占用 14339 端口。两种方式共用 `~/.local/share/gemini-mac-cli` 下的独立配置和数据。启动器不会把命令装进 PATH。需要终端命令的用户再按下文安装。

[源码安装](#源码安装) · [首次配置](#首次配置) · [命令行用法](#命令行用法) · [接入 Antigravity](#接入-antigravity) · [故障排查](#故障排查) · [更新与卸载](#更新与卸载)

## 源码安装

| 组件 | 要求 |
| --- | --- |
| macOS + Gemini Mac | 安装并登录 Gemini 桌面应用，使用简体中文界面。其他语言的控件名称可能无法识别 |
| Git 和 Swift 编译器 | 安装 Xcode 或 Xcode Command Line Tools |
| Node.js 22+ 和 npm | 仅接入 Antigravity 或运行网关测试时需要，推荐 Node.js 24 |
| Antigravity 桌面版 | 仅接入网关时需要。启动脚本使用 `/Applications/Antigravity.app` |

在终端执行 `git --version` 和 `swiftc --version`。如果缺少开发工具，先运行 `xcode-select --install`，等待系统安装结束后再继续。

### 1. 下载并编译 CLI

```sh
git clone https://github.com/Morton-Wu-PM/gemini-mac-cli.git
cd gemini-mac-cli
mkdir -p "$HOME/.local/bin"
swiftc main.swift -o "$HOME/.local/bin/gemini-mac-cli"
export PATH="$HOME/.local/bin:$PATH"
gemini-mac-cli --help
```

如果希望在新终端里直接运行 `gemini-mac-cli`，可将上面的 `export PATH` 一行加入 `~/.zshrc`。也可以始终使用完整路径 `~/.local/bin/gemini-mac-cli`。

### 2. 安装网关依赖（可选）

只用终端提问可跳过这一步。接入 Antigravity 时，请在仓库根目录执行以下命令。如没有 Node.js，请先[安装 Node.js](https://nodejs.org/zh-cn/download)。

```sh
node --version
npm --version
npm ci --ignore-scripts
node --test *.test.mjs
```

测试覆盖模型映射、对话组装和工具调用协议，不会向 Gemini 发送消息。网关复用了 [gemini-mcp-bridge](https://github.com/DaBinBinah/gemini-mcp-bridge) 的协议转换模块，无需单独安装浏览器桥接服务。

### 从源码构建启动器（可选）

在 Apple Silicon Mac 上准备好上述开发工具后，在仓库根目录运行 `./macos/build.sh`。脚本下载并校验 Node.js 24.24.0，安装锁定的依赖、运行测试、编译和本地签名，输出 `.build/Gemini-Mac-CLI-arm64.zip` 和 `.build/SHA256SUMS`。

## 首次配置

以下步骤供终端用户使用。启动器用户按[快速开始](#快速开始)授权即可。

1. 打开 Gemini Mac，完成 Google 登录，确认可以手动提问。保留一个空闲的主窗口，先保存输入框中的草稿。
2. 在 **系统设置 → 隐私与安全性 → 辅助功能** 中，允许实际运行命令的应用，例如「终端」或 iTerm。若系统另行列出 CLI，请按提示检查对应条目。辅助功能权限可控制桌面应用，请只授权你信任的程序。
3. 重新打开已授权的终端，运行下列检查。第一条检查输入框，第二条会向 Gemini 发送一次真实请求。

```sh
~/.local/bin/gemini-mac-cli --doctor
~/.local/bin/gemini-mac-cli '只回答 12 乘以 23 的整数结果。'
```

看到 `input: true` 表示找到了输入框。第二条命令应返回 `276`。若返回错误，请先看[故障排查](#故障排查)。

**后台运行**　按 ⌘H 隐藏 Gemini，保留主窗口。CLI 不主动抢占焦点。Gemini 未运行时会尝试在后台隐藏启动，首次登录和系统授权仍需手动完成。请保留 Gemini 默认快捷键 ⇧⌘N（新临时对话）和 ⇧⌘]（下一个模型），请求期间不要同时操作 Gemini。

## 命令行用法

```sh
# 直接提问，沿用 Gemini 当前模型
gemini-mac-cli '用三句话解释 Git rebase'

# 拼接问题与代码，通过标准输入发送
{ printf '%s\n' '请审查以下代码，列出两个边界情况。'; cat models.mjs; } | gemini-mac-cli

# 指定模型和思考等级
gemini-mac-cli --profile neon high '写一个带测试的二分查找函数'

# 仅切换并验证实际档位，不发送问题
gemini-mac-cli --profile hydrogen low --check-profile

# 将回答保存到本地文件
gemini-mac-cli '给出一个最小的 JavaScript 示例' > answer.md
```

| 参数 | 可选值或用途 |
| --- | --- |
| `--profile 模型 等级` | 模型可用 `hydrogen` 或 `neon`，等级可用 `low`、`medium`、`high` |
| `--check-profile` | 放在 `--profile 模型 等级` 后面，验证指定组合。会改变 Gemini 的当前选择 |
| `--doctor` | 检查辅助功能、主窗口及输入框。不会验证账号额度 |
| `--help` | 显示用法 |

不传问题时从标准输入读取，交互输入结束后按 Ctrl+D。普通提问的回答写入标准输出，诊断信息写入标准错误。每次独立调用都会创建新的临时对话，CLI 不会自动记住上一条命令。可用模型取决于账号和客户端版本。

## 接入 Antigravity

完成上面的 CLI 编译、网关依赖安装及真实提问测试后，在仓库根目录启动：

```sh
./launch.command
```

脚本会启动或复用本机网关，核对模型列表，再启动使用独立配置的 Antigravity。**使用时保留终端窗口**。普通 Antigravity 窗口仍然使用原配置。独立配置仅分开保存设置和数据，不能隔离文件系统权限。

### 会话复用和分段回答（1.1.0）

在同一 Antigravity 对话中正常追问即可。网关只保留一个活跃的 Gemini 临时对话，自动核对请求历史、工具权限、系统说明和 Gemini 窗口。匹配时只发送新增问题或工具结果。不要手动编辑正在使用的临时对话。

需要提前看到长文的前半部分时，在问题开头写 **分段流式：**，例如「分段流式：先给出算法摘要，再详细说明十个测试场景」。在流式请求中，模型按约定暂停后，网关先发第一段，再在同一个 Gemini 对话中请求续写一次。这会多用一次客户端请求。适合纯文本，避免用于改代码、精确格式或工具操作。模型没有按约定暂停时可能只收到一次输出。

单次生成时，若 Gemini 通过辅助功能暴露了中间正文，网关会转发稳定的文本前缀。当前测试的 Mac 客户端通常只在结束时暴露正文，无法保证逐字显示。工具调用等完整内容校验后才发送。

### 选择模型和思考等级

1. 在新窗口中点击输入框下方的模型名称。
2. 将鼠标悬停在 **Gemini 4 Hydrogen** 或 **Gemini 4 Neon** 上。
3. 在 **Thinking effort** 子菜单选择 **Low / Medium / High**。发送消息时，CLI 会切换并核对 Gemini 中的实际选项。

桌面菜单通过六个内置档位 ID 自动分组。网关也识别基础模型 ID 加 `thinkingLevel` 的请求，未指定等级时默认使用 Medium。无需手动填写 Google API Key 或编辑模型列表。

### 试跑一个可验证的编程任务

在另一个终端创建独立的 Node.js 示例项目。记下最后打印的目录路径。

```sh
demo="$(mktemp -d "$HOME/gemini-cart.XXXXXX")"
cd "$demo"
git init -q
cat > cart.mjs <<'JS'
export function subtotal(items) {
  return items.reduce((sum, item) => sum + item.price, 0)
}
JS
cat > cart.test.mjs <<'JS'
import test from 'node:test'
import assert from 'node:assert/strict'
import { subtotal } from './cart.mjs'

test('quantity', () => assert.equal(subtotal([{price: 7, qty: 3}]), 21))
test('default', () => assert.equal(subtotal([{price: 5}]), 5))
test('zero', () => assert.equal(subtotal([{price: 8, qty: 0}]), 0))
JS
git add cart.mjs cart.test.mjs
pwd
```

在独立 Antigravity 窗口选择 **New Project**，打开上一步打印的目录，保留 **Request Review**。在同一个对话中依次发送以下三条消息，每轮等待回答完成。

1. 「读取 cart.mjs 和 cart.test.mjs，解释计价问题，先不要修改。」
2. 「运行 node --test cart.test.mjs，告诉我通过和失败的数量。」
3. 「只修改 cart.mjs 修复问题。缺省数量按 1 件计算，数量为 0 时保留 0。重跑测试，汇报结果。」

在 Antigravity 中核对待执行命令和差异。回到示例目录的终端独立验证：

```sh
git diff -- cart.mjs cart.test.mjs
node --test cart.test.mjs
```

预期修复前 1 项通过、2 项失败；修复后 3 项全部通过，测试文件没有改动。文件修改、命令执行及审批由 Antigravity 负责，独立 CLI 只返回模型回答。

### 网关和数据位置

| 项目 | 默认位置 |
| --- | --- |
| 网关 | `http://127.0.0.1:14339`，仅监听本机 |
| 独立目录 | `~/.local/share/gemini-mac-cli/` |
| 连接配置 | 独立目录内的 `.gemini/config/config.json`，包含自动生成的本地密钥，请勿分享 |
| 桌面数据 | 独立目录内的 `data/` |
| 启动日志 | 独立目录内的 `gateway.log` 和 `app.log` |

也可在仓库根目录用 `node gateway.mjs` 单独运行网关，按 Ctrl+C 退出。使用启动脚本时，退出独立 Antigravity 实例会停止由该脚本启动的网关。已存在的独立网关需要自行关闭。

## 故障排查

| 现象 | 处理方法 |
| --- | --- |
| `command not found` | 检查 `~/.local/bin` 是否在 PATH 中。若双击启动脚本找不到 Node.js，请在能运行 `node --version` 的终端中执行 `./launch.command` |
| `Enable Accessibility` 或 `input: false` | 检查启动终端的辅助功能权限，确认 Gemini 已登录、主窗口已打开，界面为简体中文 |
| `Gemini CLI busy` 或 HTTP 429 | 同一时间只处理一个正文请求。等待上一轮完成，不要并行调用 |
| `Gemini has a draft` | 先手动保存并清空草稿。CLI 会保留现有输入 |
| 无法切换档位 | 确认 Gemini 账号可选择目标模型，检查默认快捷键，运行 `--profile neon high --check-profile` |
| 端口占用或网关未启动 | 用 `lsof -nP -iTCP:14339 -sTCP:LISTEN` 查看占用者。仅关闭自己确认的旧网关，再运行启动脚本 |
| 超时、回答缺失 | 检查 Gemini 是否仍在生成，缩小文件和工具输出范围，必要时新建对话。重试前检查 `git diff` 和已执行的命令，避免重复修改 |

查看最近日志：

```sh
tail -n 40 ~/.local/share/gemini-mac-cli/gateway.log
```

`Verified Gemini Mac` 表示已核对模型，`delta turns` 表示尝试增量输入，出现 `stale-replay` 表示已改为重放，`complete ms` 表示已提取回答，`calls` 表示检测到工具请求。实际执行结果请以 Antigravity 窗口、文件差异和测试输出为准。分享日志前请移除个人信息和敏感内容。

## 工作方式与限制

- 网关只在内存保留历史摘要指纹。重启、切换会话、修改历史、变更工具或无法核对当前窗口时，在新的临时对话中重放 Antigravity 提供的历史。自动标题在本地取首条消息的前 48 个字符，会话列表可能直接显示首句。
- 单次输入最多 131072 个 UTF-8 字节，发送后最多等待 120 秒确认回答。每次分段续写独立计时。一个编程任务可能包含多次模型调用。
- 网关会压缩工具说明。无项目模板和长度达到 20000 字符的大型内置项目模板会略去插件、技能、子代理和斜杠命令的目录段，可能影响能力发现。长历史、大文件及复杂富文本仍可能导致超时或提取不完整。
- 已在 Apple Silicon Mac 的简体中文 Gemini 界面测试。界面结构、快捷键或版本变化可能影响自动化。此项目与 Google 无官方关联。

## 更新与卸载

**升级后的权限**　用终端启动时，若终端权限仍有效，升级通常无需重新授权。直接启动时，[本地签名随构建改变](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)，macOS 可能保留旧开关但无法识别新版。遇到这种情况，退出启动器，在辅助功能列表中选中 Gemini Mac CLI，按「−」移除旧条目，再按「+」添加「应用程序」中的新版并开启权限。

**启动器版**　先退出独立窗口和启动器。更新时下载新版替换旧应用，并重新检查辅助功能权限。卸载时移除启动器并撤销授权。替换或移除应用会保留独立数据目录。

**源码版**　先退出由本项目启动的独立窗口和网关。更新时在仓库根目录执行以下命令。

```sh
git pull --ff-only
swiftc main.swift -o "$HOME/.local/bin/gemini-mac-cli"
npm ci --ignore-scripts
node --test *.test.mjs
```

卸载时将 `~/.local/bin/gemini-mac-cli` 和克隆的仓库移到废纸篓。独立数据目录可能包含对话、配置和自己创建的项目，先备份再决定是否移除。若不再需要自动化，可在系统设置中撤销相应应用的辅助功能权限。
