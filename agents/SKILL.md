---
name: copperkey
description: >-
  Use for ANY task touching API keys, tokens or secrets on a Mac with Copperkey installed: a command or
  script needs a key, the user pastes or mentions a key, setting up .env, config or MCP server env vars,
  a 401 or "missing API key" error, adding, renaming, rotating, protecting or deleting a key, finding
  where a key is used, or moving plaintext keys out of .env files. Keys live in the macOS Keychain and
  are used through the `copperkey` CLI; values must never pass through the conversation, files or commits.
---

# copperkey: API keys without the values

Every API key lives in the macOS Keychain, one item per key, named like an environment variable. You
work with names. Values exist only inside the process `copperkey run` starts. (A value that reaches the
conversation, a file or a log is sent to a model provider or ends up in git history, and cannot be
taken back.)

## Commands

| Command | Use | You may run it |
|---|---|---|
| `copperkey ls [WORD] [--json]` | names, service, hint (`sk-…a1b2`), last use. No values | yes |
| `copperkey run [VAR=]NAME... -- CMD` | run CMD with the keys in its environment; captured output is masked | yes, **preferred** |
| `copperkey NAME -- CMD` | short for `copperkey run NAME -- CMD` | yes |
| `copperkey run -- CMD` | same, names from the project's `.copperkey` file | yes |
| `copperkey scan [DIR]` | plaintext keys in `.env` files; which files use which key | yes |
| `copperkey add NAME --paste --service S [--note N]` | store the key the user has copied | only after the user says it is copied |
| `copperkey renew NAME --paste` | replace an existing value, preserving its details and protection | only after the user asks to replace this key and says the new value is copied |
| `copperkey edit NAME --service/--note` | change details; the value is untouched | yes |
| `copperkey mv OLD NEW` | rename | ask first |
| `copperkey scan DIR --import` | move plaintext keys into the keychain | ask first |
| `copperkey init [DIR]` | show which plaintext keys in `.env` files and MCP configs can be moved, and how. Changes nothing without `--yes` | yes |
| `copperkey init [DIR] --yes` | move them: edits those files, including MCP configs in the home folder | ask first |
| `copperkey edit NAME --protect/--unprotect` | require Touch ID for every read | ask first |
| `copperkey add` (interactive), `copperkey rm` | | **no**, the user runs these |
| `copperkey get NAME` | prints the value | only inside `$(...)` whose output is never shown |

## How to work

1. **A command needs a key.** Run `copperkey ls`. If it is there, use `copperkey run NAME -- CMD`. If
   not, stop and tell the user the name you need. Ask them to copy the key from the provider's site,
   then either run `copperkey add` themselves or tell you it is copied, so you can run
   `copperkey add NAME --paste --service SERVICE`. Never fill in a mock value or a key found elsewhere
   to make something run.
2. **Names.** `SERVICE_API_KEY`; add a project prefix when one service has a key per project
   (`ACME_DEEPSEEK_API_KEY`). If the program expects another variable name, inject under that name
   instead of storing a copy: `copperkey run DEEPSEEK_API_KEY=ACME_DEEPSEEK_API_KEY -- npm run dev`.
3. **Projects.** List the project's keys in a `.copperkey` file (one `NAME` or `VAR=NAME` per line) and
   start it with `copperkey run -- CMD`. `.env.example` lists variable names only.
4. **MCP servers and other configs.** Wrap the command; never put a value in the config:
   `{"command": "copperkey", "args": ["run", "TAVILY_API_KEY", "--", "npx", "-y", "tavily-mcp"]}`
5. **The user pastes a key into the chat.** Don't repeat it or write it anywhere. Tell them it is now in
   the conversation history and should be revoked and reissued, then stored as in step 1.
6. **Plaintext keys in files.** Show the plan from `copperkey init DIR`. Run it with `--yes` only after the
   user agrees; never open or edit the values yourself. Afterwards start the project with
   `copperkey -- CMD`, and pass on what it left in plaintext.
7. **Rotation.** The user can run `copperkey renew` in their terminal to select an existing key.
   If they ask you to update it and confirm they copied the new value, use `copperkey renew NAME --paste`.
   `copperkey scan` lists what uses the key.
8. **Protected keys** (`(Touch ID)` in `ls`) prompt the user on every read. Don't protect keys that
   unattended jobs need.

## Never

- Print a value: no bare `copperkey get`, `env`, `printenv`, `set -x`, `echo $X_KEY`, or `curl -v`
  showing headers. Don't pass `--no-mask`.
- Write a value into code, `.env`, config, commits, logs or replies. Refer to keys by name or hint.
- Read from or write to the clipboard yourself (`pbpaste`, `pbcopy`); use `--paste` only after the user
  says the key is copied.
- Read keys with `security` directly, or from other password managers, browsers or `~/.ssh`.
- If a value leaks anyway, tell the user which key and where, and recommend rotating it.
