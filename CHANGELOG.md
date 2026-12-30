# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

- `renew` replaces only an existing key's value. Select it in a terminal, or supply its exact name in scripts.
- `copperkey` in a terminal and `manage` open a searchable list with actions to renew, edit, rename or delete a key.
- `edit` can select a key interactively. Hints for one- and two-character values hide the entire value.

## [0.1.0] - 2026-12-05

First public version.

- `add` (clipboard-first, `--paste`), `ls`, `run`, `get`, `edit`, `mv`, `rm`, `scan`.
- `run` masks key values in captured output; `.copperkey` files list a project's keys.
- `edit --protect`: Touch ID before every read, enforced by the keychain access list.
- Values longer than `security -i` can carry are refused instead of truncated.

[0.1.0]: https://github.com/zahT3/copperkey/releases/tag/v0.1.0
