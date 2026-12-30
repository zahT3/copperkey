#!/bin/bash
# Installs Formula/copperkey.rb with Homebrew and uses the installed copperkey on a throwaway keychain.
# For CI: it adds a tap and a formula to the Homebrew it runs on.
set -euo pipefail
cd "$(dirname "$0")/.."
brew --version
brew tap-new --no-git zaht3/copperkey >/dev/null
cp Formula/copperkey.rb "$(brew --repository)/Library/Taps/zaht3/homebrew-copperkey/Formula/"
F=zaht3/copperkey/copperkey
brew install --build-from-source "$F"
brew style "$F"
brew audit --strict "$F"
brew test "$F"

CK=$(brew --prefix)/bin/copperkey
HELPER=$(brew --prefix)/opt/copperkey/libexec/copperkey-auth
T=$(mktemp -d)
export COPPERKEY_KEYCHAIN="$T/test.keychain-db" COPPERKEY_HOME="$T/state"
trap 'security delete-keychain "$COPPERKEY_KEYCHAIN" 2>/dev/null || true; rm -rf "$T"' EXIT
security create-keychain -p test "$COPPERKEY_KEYCHAIN"
security unlock-keychain -p test "$COPPERKEY_KEYCHAIN"

value=sk-test-homebrew-0123456789
printf '%s\n' "$value" | "$CK" add BREW_API_KEY
[ "$("$CK" get BREW_API_KEY)" = "$value" ]
# The child sees the key; captured output does not.
[ "$("$CK" run BREW_API_KEY -- sh -c 'echo "${#BREW_API_KEY} $BREW_API_KEY"')" = "${#value} [copperkey:BREW_API_KEY]" ]
# Protected keys must trust the path that survives `brew upgrade`, not the one with the version in it.
"$CK" edit BREW_API_KEY --protect
security dump-keychain -a "$COPPERKEY_KEYCHAIN" > "$T/acl"
grep -qF "$HELPER" "$T/acl"
! grep -qF "/Cellar/" "$T/acl" || { echo "the access list names a versioned path" >&2; exit 1; }
echo "homebrew: ok"
