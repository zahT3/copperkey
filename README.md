# Copperkey

[![test](https://github.com/zahT3/copperkey/actions/workflows/test.yml/badge.svg)](https://github.com/zahT3/copperkey/actions/workflows/test.yml)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

English | [简体中文](README.zh-CN.md)

API keys in the macOS Keychain, handed to one command at a time.

![copperkey add stores the key on the clipboard, copperkey ls lists keys without values, and copperkey run masks the key in captured output](docs/demo.gif)

No `.env` files with plaintext keys, no keys in shell history, and no key values in what your coding agent reads back.

## Install

```sh
brew install zahT3/tap/copperkey
```

Or from source:

```sh
git clone https://github.com/zahT3/copperkey && cd copperkey
make install        # links copperkey into ~/.local/bin and builds the Touch ID helper if it can
```

Requires macOS and Python 3.9 or later (the system `python3` works). The Touch ID helper, needed only for `--protect`, is built when the Xcode command line tools are installed.

`make uninstall` removes the link. Your keys stay in the keychain; delete them with `copperkey rm` or in Keychain Access.

To move from a source install to Homebrew, run `make uninstall` in the clone first, or whichever
`copperkey` comes first on your `PATH` wins (`which -a copperkey` lists them). Both read the same keys.
Protected keys trust the helper they were saved with, so macOS asks before the other one reads them.
To make a key trust the new helper, unset `COPPERKEY_AUTH` if you set it, and run:

```sh
copperkey edit NAME --unprotect && copperkey edit NAME --protect
```

The key is unprotected between the two commands, so check that `copperkey ls NAME` shows `(Touch ID)` afterwards.

Copperkey is macOS only. Listing without reading values, and Touch ID per key, both rest on the macOS Keychain.

## Use

Already have keys in `.env` files or MCP server configs? Move them all at once:

```sh
copperkey init ~/code                # shows what it will change, then asks once
```

`init` stores each key, reads it back to check it, and only then edits the files. In `.env` files the
key's line becomes a comment, and the names go into a `.copperkey` file, so you start the project with
`copperkey -- CMD`. MCP servers are changed to start through `copperkey run`. It covers project configs
and those of Claude Code, Claude Desktop, Cursor, Windsurf, VS Code, Gemini CLI and Copilot CLI.
Anything it cannot move safely stays as it is and is listed with the reason. There is no backup
of the edited files, since that would be another plaintext copy.

To replace an existing key, copy its new value and run `copperkey renew`. Type part of a name,
service or note to filter the list. Use ↑ and ↓ to select a key, then press Enter. Check the name
and masked hint before confirming. If the clipboard has no key-like value, enter the new value at
the hidden prompt.

```sh
copperkey                            # choose a key, then an action
copperkey renew anthropic            # open a filtered picker
copperkey renew ANTHROPIC_API_KEY    # skip the picker
```

Esc goes back or cancels. Ctrl-U clears the filter. Renewal keeps the service, note, creation
date, last use and Touch ID settings. After a successful clipboard update, Copperkey clears the
clipboard if the same value is still there. Scripts must use an exact existing name with
`copperkey renew NAME --paste` or provide a single line on stdin. Neither asks for confirmation
when stdin is redirected.

| Command | What it does |
|---|---|
| `copperkey manage [WORD]` | Browse, renew, edit, rename or delete a key. Running `copperkey` in a terminal opens the same list. Browsing reads metadata only. |
| `copperkey renew [NAME or WORD]` | Replace just the value of an existing key. Omit the name to pick one. |
| `copperkey add [NAME]` | Store a key. Copy it first: Copperkey offers the clipboard value and a name, guesses the service, and clears the clipboard after saving. `--paste` does the same without prompts. |
| `copperkey ls [WORD]` | List keys with their service, a hint like `sk-…a1b2`, and when they were last used. Never reads values. `--json` for scripts. |
| `copperkey run NAME... -- CMD` | Run `CMD` with those keys in its environment. `VAR=NAME` injects a key under another variable name. `run` can be left out: `copperkey NAME -- CMD`. |
| `copperkey run -- CMD` | Same, with names read from the nearest `.copperkey` file (one name or `VAR=NAME` per line). |
| `copperkey get NAME` | Print a value, for `$(copperkey get NAME)`. |
| `copperkey edit [NAME]` | Change the service or note. Omit the name to pick one. `--protect` makes every read ask for Touch ID. |
| `copperkey mv OLD NEW` / `rm NAME` | Rename or delete. |
| `copperkey scan [DIR]` | Find plaintext keys in `.env` files and the files that use each stored key. `--import` copies plaintext keys into the keychain and leaves the files alone. |
| `copperkey init [DIR]` | Move plaintext keys out of `.env` files and MCP configs, after one confirmation. Without a terminal it only shows the plan, unless you add `--yes`. |

Name keys like environment variables: `SERVICE_API_KEY`, or `PROJECT_SERVICE_API_KEY` when one service has a key per project.

## How it works

Each key is a generic password in your login keychain, with service `apikey/NAME`. Its service, hint and creation date are kept as JSON in the item's generic attribute; the note is the item's comment. You can see and delete the same items in Keychain Access by searching `apikey/`.

Values go to `/usr/bin/security` on stdin, never as process arguments. `run` puts values only into the child's environment. When the child's output is not a terminal, for example when an agent captures it, `run` replaces any key value in that output with `[copperkey:NAME]`. In your own terminal, output passes through untouched, so colors and interactive programs keep working. `--no-mask` turns masking off.

Protected keys trust only the small `copperkey-auth` helper in the keychain's access list. The helper asks for Touch ID before it reads. Any other program, `security` included, gets a macOS prompt instead of the value.

Last-use times are kept in `~/Library/Application Support/Copperkey/last-used.json` (names and times only).

## What it protects against

Copperkey is for keeping keys out of places they leak from: `.env` files, shell history, logs, and an agent's transcript.

| Threat | Covered |
|---|---|
| Keys committed or copied from `.env` files | Yes: keys live in the keychain; `scan` finds the ones that don't. |
| A program prints a key and an agent reads it | Yes, when the program runs through `copperkey run` and its output is captured. |
| An agent quietly reads a key it was not given | Only for protected keys. Any process running as you can read unprotected keychain items. |
| A program you run with a key misuses it | No. The program has the key. |

To keep a key from the agent entirely, put it behind a credential-injecting proxy such as [nono](https://nono.sh), so the agent's process holds only a placeholder.

### Limits

- `init` does not edit TOML (Codex), JSON with comments, keys in an MCP server's `args`, `headers` or URL, or shell scripts. It lists the ones it finds, including in `.envrc`, but does not look in files like `~/.zshrc`.
- `init` cannot clean git history or backups. Replace keys that were ever committed or shared.
- Values shorter than 8 characters are not masked: replacing them would garble ordinary output.
- Masking replaces the exact value. A program that prints a key encoded (base64, URL-escaped) or cut into pieces gets past it.
- `security -i` reads at most 4096 bytes per line, so a value can be about 4000 bytes. Longer values are refused, never truncated.
- Protection is tied to the helper binary. Rebuilding or moving it makes macOS ask again for protected keys.
- The Touch ID prompt shows a reason supplied by whoever started the helper. Read the prompt; another program can ask for a protected key with its own wording.
- Protecting a key means interactive approval for each read, so don't protect keys that unattended jobs need.

## For coding agents

[`agents/SKILL.md`](agents/SKILL.md) tells an agent how to use Copperkey: ask the user to copy a key, store it with `--paste`, run commands with `copperkey run`, never print values. It works as a Claude Code skill and as plain instructions for other agents.

## Similar tools

[envchain](https://github.com/sorah/envchain) groups keychain variables into namespaces; [envchain-xtra](https://github.com/nvk/envchain-xtra) adds binary approval. [1Password CLI](https://developer.1password.com/docs/cli/) `op run` resolves `op://` references and masks output by default. Copperkey keeps one key per item with a hint and a last-use time, adds keys from the clipboard, masks only when output is captured, and needs nothing beyond macOS.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report vulnerabilities privately: [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
