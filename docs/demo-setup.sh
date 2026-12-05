# Sourced by demo.tape. Records against a throwaway keychain and a fake clipboard,
# so making the demo never touches real keys or the real clipboard.
ROOT=$(pwd -P)
T=$(cd "$(mktemp -d)" && pwd -P)
export COPPERKEY_KEYCHAIN="$T/demo.keychain-db" COPPERKEY_HOME="$T/state"
security create-keychain -p demo "$COPPERKEY_KEYCHAIN"
security unlock-keychain -p demo "$COPPERKEY_KEYCHAIN"
demo_cleanup() { security delete-keychain "$COPPERKEY_KEYCHAIN" 2>/dev/null; rm -rf "$T"; }

mkdir "$T/bin" "$T/app"
printf '#!/bin/sh\ncat "%s/clip" 2>/dev/null\n' "$T" > "$T/bin/pbpaste"
printf '#!/bin/sh\ncat > "%s/clip"\n' "$T" > "$T/bin/pbcopy"
chmod +x "$T/bin/pbpaste" "$T/bin/pbcopy"
ln -s "$ROOT/copperkey" "$T/bin/copperkey"
export PATH="$T/bin:$PATH"

printf 'import os\nprint("Authorization: Bearer", os.environ["OPENROUTER_API_KEY"])\n' > "$T/app/app.py"
printf 'ghp_demo0000000000000000000000000000Q7RS\n' | copperkey add GITHUB_TOKEN --note "releases" >/dev/null
printf 'sk-or-v1-demo00000000000000000000000000000000WXYZ' > "$T/clip"
cd "$T/app" || return
