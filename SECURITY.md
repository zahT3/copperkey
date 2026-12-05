# Security

Copperkey handles credentials, so please report vulnerabilities privately through
[GitHub security advisories](https://github.com/zahT3/copperkey/security/advisories/new),
not public issues. Expect a first reply within a week.

In scope: anything that makes Copperkey reveal, truncate, lose or write a value somewhere other
than the keychain item it names, or lets a process read a protected key without Touch ID.

Out of scope: a process running as you reading unprotected keys, and programs misusing keys you
passed to them with `copperkey run`. The README's "What it protects against" section explains why.
