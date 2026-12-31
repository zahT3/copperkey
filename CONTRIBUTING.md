# Contributing

Bug reports and small fixes are welcome. For a new command or a new platform, open an issue first.

## Develop

```sh
make test    # builds the helper, then runs tests/test.sh
make lint    # py_compile, plus shellcheck if it is installed
```

The tests use a throwaway keychain, a fake clipboard and a fake Touch ID helper. They never touch your
login keychain or the real clipboard, and a change must keep it that way.

## Rules for changes

- Copperkey is one Python file with no dependencies beyond macOS and the system `python3` (3.9). Keep both.
- Only the `Keychain` class talks to `security` and the helper.
- A key value may exist in three places: the keychain item, `security`'s stdin, and the child's
  environment. A change that puts one anywhere else (argv, a file, a log, an error message) needs a
  reason in the pull request, and a test.
- `init` is the one command that edits a user's files. It must never remove a value it has not just read
  back from the keychain, and must report what it leaves behind.
- Every behavior change gets a check in `tests/test.sh` and a line in `CHANGELOG.md`.

Security problems go through [private advisories](SECURITY.md), not issues.
