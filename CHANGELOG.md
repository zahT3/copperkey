# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.3.0] - 2026-12-31

Added

- `init` moves plaintext keys out of `.env` files and MCP server configs in one go: it shows the plan, asks
  once, stores and checks every key, and only then edits the files. Projects get a `.copperkey` file, and
  MCP servers start through `copperkey run`.
- Install with Homebrew: `brew install zahT3/tap/copperkey`.

Fixed

- The hint of a short value with a long prefix (`sk-ant-api03-…`) could show nearly all of it.

## [0.2.0] - 2026-12-30

Added

- `renew` replaces only an existing key's value. Select it in a terminal, or supply its exact name in scripts.
- `copperkey` in a terminal and `manage` open a searchable list with actions to renew, edit, rename or delete a key.
- `edit` can select a key interactively. Hints for one- and two-character values hide the entire value.

Fixed

- Turning protection on or off could delete a key when the new item could not be saved (value or note too
  long, Touch ID helper missing, keychain locked). Lengths and the helper are now checked first, and the old
  value stays stored until the new item exists.
- `get` and `run` returned non-ASCII values as hex.
- `run` refuses one variable given two different keys, instead of silently using the last.
- Questions appear on the terminal when stdout is redirected.
- No more tracebacks when a command is not executable or a reader closes the pipe early (`| head`).

Changed

- `run` can be left out: `copperkey NAME -- CMD`, or `copperkey -- CMD` with a `.copperkey` file.
- `add` asks only for a name. The service is guessed; change it or add a note with `edit`.
- `run` reports every missing key at once.
- `make install` works without the Xcode command line tools (no Touch ID helper then), and says so when
  `~/.local/bin` is not on `PATH`.
- `get` and `run` look up only the keys they need, all at the same time, instead of listing the whole keychain.

## [0.1.0] - 2026-12-05

First public version.

- `add` (clipboard-first, `--paste`), `ls`, `run`, `get`, `edit`, `mv`, `rm`, `scan`.
- `run` masks key values in captured output; `.copperkey` files list a project's keys.
- `edit --protect`: Touch ID before every read, enforced by the keychain access list.
- Values longer than `security -i` can carry are refused instead of truncated.

[Unreleased]: https://github.com/zahT3/copperkey/compare/v0.3.0...main
[0.3.0]: https://github.com/zahT3/copperkey/releases/tag/v0.3.0
[0.2.0]: https://github.com/zahT3/copperkey/releases/tag/v0.2.0
[0.1.0]: https://github.com/zahT3/copperkey/releases/tag/v0.1.0
