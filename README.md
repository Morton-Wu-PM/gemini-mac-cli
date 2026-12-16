# gemini-mac-cli

在 macOS 上使用已登录的 Gemini 主窗口。运行方需要辅助功能权限。启动 Antigravity 时不会主动打开 Gemini。首次请求时若 Gemini 未运行，会尝试用 macOS 的后台隐藏方式启动。已运行时保持原有可见性，使用发往 Gemini 进程的快捷键创建临时对话和切换档位，不激活窗口。可以用 ⌘H 隐藏 Gemini，请保留主窗口且不要在请求中操作它。临时对话仍会发送到 Google。不要输入密钥或未经授权的代码。

```sh
mkdir -p ~/.local/bin
swiftc main.swift -o ~/.local/bin/gemini-mac-cli
npm ci --ignore-scripts
~/.local/bin/gemini-mac-cli --doctor
~/.local/bin/gemini-mac-cli '只回答 12 乘 23 的结果'
printf '写一个 Python 函数求平方' | ~/.local/bin/gemini-mac-cli
./launch.command
```

启动脚本为 Antigravity 使用单独的 HOME 和数据目录 ~/.local/share/gemini-mac-cli，保留主配置。在这个实例中，提示、工具描述、文件上下文均可能发往 Gemini Mac。建议用小型项目、精简 Agent 和绝对路径。仅支持单个请求，最多 131072 字节，等待回复上限 120 秒。长文本、复杂富文本和非中文界面可能无法正确识别。默认使用客户端当前所选模型，无法从本地推断额度扣减。

本机网关仅监听 127.0.0.1:14339，使用随机密钥，借用 gemini-mcp-bridge 的 GenAI 协议转换模块，无需运行 Chrome 或 Magpie。等待整条回答生成后才向调用方发送内容。独立使用网关可运行 node gateway.mjs，结束时按 Ctrl+C。退出独立桌面实例后，启动脚本会停止由它启动的网关。

## 选择模型与思考等级

点击输入框下方的模型按钮，将鼠标悬停在 Gemini 4 Hydrogen 或 Gemini 4 Neon 上，在右侧 Thinking effort 子菜单选择 Low、Medium 或 High。直接点击模型行会使用当前档位。桌面端需要在 models.list 注册每个模型的 -low、-medium、-high 三个内置 ID，才能自动分组并显示子菜单。网关读取请求中的 thinkingLevel，未传入时使用中档。切换会在发送请求时生效，CLI 会读取中文 Gemini Mac 的模型控件核对结果。Carbon 在测试机器上无法切换，未加入菜单。旧组合 ID 仅供历史会话兼容。

可用 `node --test models.test.mjs` 检查映射。直接调用下列命令可单独验证 Gemini Mac 控件。

```sh
gemini-mac-cli --profile neon high '计算 13 乘以 86'
gemini-mac-cli --profile hydrogen low --check-profile
```

## 多轮对话与超时

每轮都从 Antigravity 取回有序的用户、助手和工具消息，在新的 Gemini 临时对话中重放。网关不另存正文。自动标题使用首条消息的前 48 个字符在本地生成，避免与正文争用同一个客户端。会话列表中可能直接显示首句，请勿输入敏感信息。

网关使用 gemini-mcp-bridge 的紧凑工具描述，保留参数名、类型和必填约束。遇到 Antigravity 无项目模板或长度达到 20000 个字符的内置项目模板时，会略去 featured_plugins、skills、subagents 和 slash_commands 目录段。技能发现、子代理等行为可能受影响。保留工作区路径、沙箱、权限和其他系统段。工具返回和用户对话不会为了缩短输入而截断。长会话、项目上下文、大型文件仍可能触发客户端限制，131072 字节是本地输入上限，不是可稳定处理的承诺。

可运行 `node --test *.test.mjs` 验证档位和消息组织。运行日志位于 `~/.local/share/gemini-mac-cli/gateway.log`，其中 stats 依次记录消息段数、系统说明字符数和工具数。Mac exit 0 后的 ms 是 Gemini Mac 调用耗时。是否已送达还需核对 Antigravity 对话里的回复。

## 代码项目

启动独立窗口后，通过 New Project 选择代码目录，保留 Request Review。第一次可以先让它读取一个已知文件，核对内容后再要求修改和运行测试。需要审查时在 Antigravity 核对具体差异或命令。网关负责传递工具调用与结果，执行和审批由 Antigravity 负责。Gemini 会收到提示和工具输出，包括读到的文件内容。请只选择适合发送给 Gemini 的项目。

客户端有时会把带文件链接的答案显示成富文本。CLI 读取本轮问题和复制按钮之间的文本、富文本和代码块。模型标签已经匹配时会跳过重复打开选择器。一次编程请求可能多次往返 Gemini，每次都要在新的临时对话核对模型和匹配问题。请保留 Gemini 的默认快捷键 ⇧⌘N 和 ⇧⌘]。若主窗口被关闭、账号登出或快捷键失效，调用可能失败。日志的 calls 行只列出检测到的工具名，是否执行成功仍要看工具结果和实际文件。中断后请先检查工作区与未结束的命令，避免重复执行产生副作用。
