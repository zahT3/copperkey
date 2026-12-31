# Copperkey

[![test](https://github.com/zahT3/copperkey/actions/workflows/test.yml/badge.svg)](https://github.com/zahT3/copperkey/actions/workflows/test.yml)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[English](README.md) | 简体中文

把 API key 存进 macOS 钥匙串，每次只交给一条命令。

![copperkey add 存入剪贴板里的 key，copperkey ls 列出 key 但不显示值，copperkey run 在被捕获的输出里把 key 打码](docs/demo.gif)

不再有存着明文 key 的 `.env` 文件，shell 历史里没有 key，编程 agent 读回的输出里也没有 key 的值。

## 安装

```sh
brew install zahT3/tap/copperkey
```

或者从源码安装：

```sh
git clone https://github.com/zahT3/copperkey && cd copperkey
make install        # 把 copperkey 链接到 ~/.local/bin，并在条件允许时编译 Touch ID 辅助程序
```

需要 macOS 和 Python 3.9 或更新版本（系统自带的 `python3` 就行）。Touch ID 辅助程序只有 `--protect` 会用到，装了 Xcode 命令行工具时会自动编译。

`make uninstall` 删除这个链接。key 仍留在钥匙串里，用 `copperkey rm` 或"钥匙串访问"删除。

从源码安装改用 Homebrew 时，先在克隆的仓库里运行 `make uninstall`，否则 `PATH` 里排在前面的 `copperkey` 会生效（用 `which -a copperkey` 查看）。两种安装读取的是同一批 key。受保护的 key 只信任保存它时用的辅助程序，换另一个来读时 macOS 会先询问。要让 key 信任新的辅助程序，先取消 `COPPERKEY_AUTH`（如果设置过），再运行：

```sh
copperkey edit NAME --unprotect && copperkey edit NAME --protect
```

两条命令之间 key 会短暂失去保护，完成后用 `copperkey ls NAME` 确认它带有 `(Touch ID)`。

Copperkey 只支持 macOS。不读值就能列出 key、给单个 key 加 Touch ID，这两件事都依赖 macOS 钥匙串。

## 用法

**已有的 key 散落在 `.env` 文件或 MCP 配置里**时，一次全部搬走：

```sh
copperkey init ~/code        # 先列出会改什么，只问一次
```

`init` 先存好每个 key，再读回来核对，全部一致才修改文件。`.env` 里 key 所在的行会变成一条注释，名字写进 `.copperkey` 文件，之后用 `copperkey -- CMD` 启动项目。MCP 服务会改为通过 `copperkey run` 启动，范围包括项目内的配置，以及 Claude Code、Claude Desktop、Cursor、Windsurf、VS Code、Gemini CLI 和 Copilot CLI 的配置。不能安全搬走的内容保持原样，并列出原因。它不会备份改过的文件，因为备份就是又一份明文。

**更新已有密钥**时，先复制新值，再在终端运行 `copperkey renew`。输入名字、服务商或备注来筛选，用 ↑ ↓ 选择，按回车。核对名称和新值的打码提示，再按回车确认。没有合适的剪贴板内容时，按提示输入新值，屏幕不会显示输入内容。

```sh
copperkey                    # 选中一项后可更新值、改资料、重命名或删除
copperkey renew anthropic    # 先筛选出与 anthropic 相关的密钥
copperkey renew ANTHROPIC_API_KEY    # 已知完整名称时直接更新
```

在列表里按 Esc 返回或取消，按 Ctrl-U 清空筛选。更新只替换已存在的值，保留服务商、备注、创建日期、使用记录和 Touch ID 设置。更新成功后，若剪贴板仍是刚才使用的密钥，Copperkey 会清空它。脚本必须给出完整名称，可用 `copperkey renew NAME --paste`，也可通过标准输入传入一行新值。脚本执行时不会再提问。

| 命令 | 作用 |
|---|---|
| `copperkey manage [关键词]` | 打开交互列表。直接在终端输入 `copperkey` 也可进入。浏览列表不读取密钥值。 |
| `copperkey renew [名称或关键词]` | 只更新密钥值。省略名称时从列表选择。 |
| `copperkey add [NAME]` | 存一个 key。先复制它：Copperkey 会问是否使用剪贴板里的值、叫什么名字，服务商自动判断，存好后清空剪贴板。`--paste` 做同样的事，但不提问。 |
| `copperkey ls [WORD]` | 列出 key 的服务商、形如 `sk-…a1b2` 的提示和上次使用时间。不读取值。`--json` 供脚本使用。 |
| `copperkey run NAME... -- CMD` | 运行 `CMD`，并把这些 key 放进它的环境变量。`VAR=NAME` 可以换一个变量名注入。`run` 可以省略：`copperkey NAME -- CMD`。 |
| `copperkey run -- CMD` | 同上，key 的名字从最近的 `.copperkey` 文件读取（每行一个名字或 `VAR=NAME`）。 |
| `copperkey get NAME` | 打印值，用于 `$(copperkey get NAME)`。 |
| `copperkey edit [NAME]` | 修改服务商或备注。省略名称时从列表选择。`--protect` 让每次读取都要 Touch ID。 |
| `copperkey mv OLD NEW` / `rm NAME` | 重命名或删除。 |
| `copperkey scan [DIR]` | 找出 `.env` 文件里的明文 key，以及用到每个已存 key 的文件。`--import` 把明文 key 复制进钥匙串，不改动文件。 |
| `copperkey init [DIR]` | 把明文 key 从 `.env` 文件和 MCP 配置里搬走，只确认一次。不在终端里运行时只显示计划，加 `--yes` 才执行。 |

key 的名字按环境变量的写法起：`SERVICE_API_KEY`；同一个服务每个项目各有一个 key 时，写成 `PROJECT_SERVICE_API_KEY`。

## 工作原理

每个 key 是登录钥匙串里的一条通用密码，服务名是 `apikey/NAME`。服务商、提示和创建日期以 JSON 存在这条记录的 generic 属性里，备注存在记录的注释里。在"钥匙串访问"里搜 `apikey/`，能看到并删除同样的记录。

值通过标准输入交给 `/usr/bin/security`，不出现在进程参数里。`run` 只把值放进子进程的环境变量。子进程的输出不是终端时（例如被 agent 捕获），`run` 会把输出里出现的 key 值换成 `[copperkey:NAME]`。在你自己的终端里输出原样通过，所以颜色和交互式程序照常工作。`--no-mask` 关闭打码。

受保护的 key 在钥匙串的访问列表里只信任 `copperkey-auth` 这个小辅助程序。它读取前先要求 Touch ID。其他程序，包括 `security`，拿到的是 macOS 的授权弹窗，拿不到值。

上次使用时间记在 `~/Library/Application Support/Copperkey/last-used.json`，里面只有名字和时间。

## 它防什么

Copperkey 的用处是让 key 远离容易泄漏的地方：`.env` 文件、shell 历史、日志和 agent 的对话记录。

| 威胁 | 是否覆盖 |
|---|---|
| key 随 `.env` 文件被提交或被复制走 | 是：key 存在钥匙串里；`scan` 能找出还没存进去的。 |
| 程序把 key 打印出来，被 agent 读到 | 是，前提是程序通过 `copperkey run` 运行，且输出是被捕获的。 |
| agent 悄悄读取没有交给它的 key | 只对受保护的 key 有效。以你的身份运行的任何进程，都能读未受保护的钥匙串条目。 |
| 你交给了 key 的程序滥用它 | 否。程序已经拿到 key 了。 |

想让 agent 完全接触不到某个 key，可以把它放在注入凭证的代理后面，例如 [nono](https://nono.sh)，这样 agent 的进程里只有一个占位符。

### 限制

- `init` 不修改 TOML（Codex）、带注释的 JSON、写在 MCP 服务的 `args`、`headers` 或网址里的 key，也不修改 shell 脚本。发现的都会列出来，包括 `.envrc` 里的，但不会检查 `~/.zshrc` 这类文件。
- `init` 清理不了 git 历史和备份。曾经提交或分享过的 key 请换新。
- 少于 8 个字符的值不打码，否则会误伤普通输出。
- 打码只替换原样出现的值。程序把 key 编码（base64、URL 转义）或拆开后再打印，打码就不起作用。
- `security -i` 每行最多读 4096 字节，所以一个值最长约 4000 字节。更长的值会被拒绝，不会被截断。
- 保护是绑定在辅助程序这个二进制文件上的。重新编译或移动它之后，macOS 会对受保护的 key 重新询问。
- Touch ID 弹窗上显示的理由，由启动辅助程序的一方提供。请看清弹窗内容；别的程序也可以用自己的措辞来请求受保护的 key。
- 保护一个 key，意味着每次读取都要人来确认，所以无人值守任务要用的 key 不要加保护。

## 给编程 agent

[`agents/SKILL.md`](agents/SKILL.md) 告诉 agent 怎么用 Copperkey：请用户复制 key，用 `--paste` 存入，用 `copperkey run` 运行命令，不打印值。它可以直接当作 Claude Code 的 skill，也可以作为普通说明交给其他 agent。这份文件是英文的。

## 同类工具

[envchain](https://github.com/sorah/envchain) 把钥匙串里的变量按命名空间分组；[envchain-xtra](https://github.com/nvk/envchain-xtra) 增加了按二进制授权。[1Password CLI](https://developer.1password.com/docs/cli/) 的 `op run` 解析 `op://` 引用，默认给输出打码。Copperkey 的做法是一个 key 一条记录，带提示和上次使用时间；从剪贴板添加 key；只在输出被捕获时打码；除 macOS 外不需要别的东西。

## 参与贡献

见 [CONTRIBUTING.md](CONTRIBUTING.md)（英文）。安全漏洞请私下报告：[SECURITY.md](SECURITY.md)。

## 许可证

[MIT](LICENSE)
