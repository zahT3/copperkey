# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow [Semantic Versioning](https://semver.org/).

## 0.1.0 (unreleased)

First public version.

- `add` (clipboard-first, `--paste`), `ls`, `run`, `get`, `edit`, `mv`, `rm`, `scan`.
- `run` masks key values in captured output; `.copperkey` files list a project's keys.
- `edit --protect`: Touch ID before every read, enforced by the keychain access list.
- Values longer than `security -i` can carry are refused instead of truncated.
