#!/bin/bash
# Runs copperkey against a throwaway keychain, a fake clipboard and a fake Touch ID helper.
# Never touches the login keychain or the real clipboard.
set -euo pipefail
exec </dev/null  # run from a terminal, commands would stop to ask questions

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CK="$ROOT/copperkey"
T=$(cd "$(mktemp -d)" && pwd -P)
export COPPERKEY_KEYCHAIN="$T/test.keychain-db" COPPERKEY_HOME="$T/state" COPPERKEY_AUTH="$T/bin/fake-auth"
security create-keychain -p test "$COPPERKEY_KEYCHAIN"
security unlock-keychain -p test "$COPPERKEY_KEYCHAIN"
cleanup() { security delete-keychain "$COPPERKEY_KEYCHAIN" 2>/dev/null || true; rm -rf "$T"; }
trap cleanup EXIT

fail() { echo "FAIL: $*"; exit 1; }
pass=0
ok() { pass=$((pass + 1)); }

mkdir "$T/bin"
printf '#!/bin/sh\ncat "%s/clip" 2>/dev/null\n' "$T" > "$T/bin/pbpaste"
printf '#!/bin/sh\ncat > "%s/clip"\n' "$T" > "$T/bin/pbcopy"
printf '#!/bin/sh\necho "copperkey-auth: not approved" >&2\nexit 1\n' > "$T/bin/fake-auth"
chmod +x "$T/bin/"*
export PATH="$T/bin:$PATH"

"$CK" ls | grep -q 'No keys yet' || fail "empty keychain message"; ok

# add from stdin with flags; ls shows a table and never the value
echo 'sk-or-v1-abc"def' | "$CK" add OPENROUTER_API_KEY --note "LLM routing" >/dev/null
[ "$("$CK" get OPENROUTER_API_KEY)" = 'sk-or-v1-abc"def' ] || fail "get returns the stored value"; ok
"$CK" ls | grep -q '^NAME  *SERVICE  *KEY  *LAST USED  *CREATED  *NOTE$' || fail "ls header"; ok
"$CK" ls | grep -q '^OPENROUTER_API_KEY  *openrouter  *sk-or-v1-…ef  *just now  *[0-9-]\{10\}  *LLM routing$' \
  || fail "ls row: $("$CK" ls)"; ok
"$CK" ls --json | grep -q 'abc"def' && fail "ls --json leaks a value"; ok
"$CK" ls --json | python3 -c 'import json,sys; k=json.load(sys.stdin)[0]; assert k["service"]=="openrouter" and not k["protected"]' \
  || fail "ls --json fields"; ok

# replacing needs --force when not interactive; details survive
echo 'new-value' | "$CK" add OPENROUTER_API_KEY 2>/dev/null && fail "replaced without --force"; ok
echo 'new-value' | "$CK" add OPENROUTER_API_KEY --force >/dev/null
[ "$("$CK" get OPENROUTER_API_KEY)" = 'new-value' ] || fail "--force replaces the value"; ok
"$CK" ls | grep -q 'openrouter .*LLM routing' || fail "replacing kept service and note"; ok

# service is guessed from [PROJECT_]SERVICE_API_KEY
echo 'ds-value-1234567890' | "$CK" add ACME_DEEPSEEK_API_KEY >/dev/null
"$CK" ls acme | grep -q 'ACME_DEEPSEEK_API_KEY  *deepseek ' || fail "service guess from name"; ok

# --paste reads the clipboard, then clears it
printf 'tvly-dev-0123456789abcd' > "$T/clip"
out=$("$CK" add TAVILY_API_KEY --paste)
echo "$out" | grep -q 'Saved TAVILY_API_KEY  tvly-…abcd, clipboard cleared' || fail "--paste output: $out"; ok
[ -s "$T/clip" ] && fail "clipboard not cleared"; ok
"$CK" add EMPTY_KEY --paste 2>/dev/null && fail "--paste with empty clipboard"; ok

# Renewal updates an existing value without changing its identity, details or last use.
echo 'start-value' | "$CK" add PICK_ALPHA_KEY --service alpha --note "keep this" >/dev/null
echo 'other-value' | "$CK" add PICK_BETA_KEY --service beta --note "other" >/dev/null
previous=$("$CK" ls pick_alpha --json)
printf 'single-use-fixture-1234' > "$T/clip"
"$CK" renew PICK_MISSING_KEY --paste >/dev/null 2>&1 && fail "renew created a key"; ok
[ -s "$T/clip" ] || fail "renew consumed clipboard on error"; ok
"$CK" renew pick --paste >/dev/null 2>&1 && fail "renew accepted partial name in script"; ok
"$CK" renew --paste >/dev/null 2>&1 && fail "renew picked a name in script"; ok
out=$("$CK" renew PICK_ALPHA_KEY --paste)
echo "$out" | grep -q 'single-use-fixture' && fail "renew output leaked a value"; ok
[ ! -s "$T/clip" ] || fail "renew left the pasted value"; ok
"$CK" ls pick_alpha --json | python3 -c 'import sys,json
a,b=json.loads(sys.argv[1])[0],json.load(sys.stdin)[0]
assert a.pop("hint")!=b.pop("hint") and a==b' "$previous" || fail "renew changed metadata"; ok
[ "$("$CK" get PICK_ALPHA_KEY)" = single-use-fixture-1234 ] || fail "renew --paste"; ok
printf 'one\ntwo\n' | "$CK" renew PICK_ALPHA_KEY >/dev/null 2>&1 && fail "renew multiline"; ok
"$CK" renew PICK_ALPHA_KEY </dev/null >/dev/null 2>&1 && fail "renew empty"; ok
[ "$("$CK" get PICK_ALPHA_KEY)" = single-use-fixture-1234 ] || fail "failed renew changed value"; ok
printf 'renewed-via-pipe' | "$CK" renew PICK_ALPHA_KEY >/dev/null
[ "$("$CK" get PICK_ALPHA_KEY)" = renewed-via-pipe ] || fail "renew stdin"; ok
printf 'xy' | "$CK" add TINY_KEY >/dev/null
"$CK" ls tiny | grep -q 'xy' && fail "two-character value visible in hint"; ok
python3 "$ROOT/tests/terminal.py" "$CK" "$T" || fail "interactive key selection"; ok

# edit, mv, rm
"$CK" edit TAVILY_API_KEY --note "search" >/dev/null
"$CK" ls tavily | grep -q 'tavily .*search$' || fail "edit note"; ok
[ "$("$CK" get TAVILY_API_KEY)" = 'tvly-dev-0123456789abcd' ] || fail "edit kept the value"; ok
"$CK" mv TAVILY_API_KEY WORK_TAVILY_API_KEY >/dev/null
[ "$("$CK" get WORK_TAVILY_API_KEY)" = 'tvly-dev-0123456789abcd' ] || fail "mv value"; ok
"$CK" get TAVILY_API_KEY >/dev/null 2>&1 && fail "mv left the old name"; ok
"$CK" mv WORK_TAVILY_API_KEY OPENROUTER_API_KEY 2>/dev/null && fail "mv onto an existing name"; ok
"$CK" rm WORK_TAVILY_API_KEY 2>/dev/null && fail "rm without --yes"; ok
"$CK" rm WORK_TAVILY_API_KEY --yes >/dev/null
"$CK" ls | grep -q WORK_TAVILY && fail "rm --yes"; ok

# run: injects, renames, suggests
out=$("$CK" run OPENROUTER_API_KEY -- sh -c 'test "$OPENROUTER_API_KEY" = new-value && echo injected')
[ "$out" = injected ] || fail "run injects"; ok
out=$("$CK" run DEEPSEEK_API_KEY=ACME_DEEPSEEK_API_KEY -- sh -c 'test "$DEEPSEEK_API_KEY" = ds-value-1234567890 && echo renamed')
[ "$out" = renamed ] || fail "VAR=NAME"; ok
err=$("$CK" run OPENROUTER_APIKEY -- true 2>&1) && fail "typo should fail"; ok
echo "$err" | grep -q 'Did you mean OPENROUTER_API_KEY' || fail "typo suggestion: $err"; ok
err=$("$CK" get openrouter_api_key 2>&1) && fail "lowercase should fail"; ok
echo "$err" | grep -q 'Did you mean OPENROUTER_API_KEY' || fail "lowercase suggestion: $err"; ok

# run masks values when output is captured, on both streams; exit codes pass through
out=$("$CK" run ACME_DEEPSEEK_API_KEY -- sh -c 'echo "key=$ACME_DEEPSEEK_API_KEY"; echo "err $ACME_DEEPSEEK_API_KEY" >&2' 2>&1)
echo "$out" | grep -q 'ds-value' && fail "value leaked through run: $out"; ok
[ "$(echo "$out" | grep -c '\[copperkey:ACME_DEEPSEEK_API_KEY\]')" = 2 ] || fail "both streams masked: $out"; ok
out=$("$CK" run ACME_DEEPSEEK_API_KEY -- sh -c 'printf "%s" "${ACME_DEEPSEEK_API_KEY%???????}"; sleep 0.2; printf "%s\n" "${ACME_DEEPSEEK_API_KEY#????????????}"')
[ "$out" = '[copperkey:ACME_DEEPSEEK_API_KEY]' ] || fail "value split across writes was not masked: $out"; ok
"$CK" run ACME_DEEPSEEK_API_KEY -- sh -c 'exit 7' && fail "exit code"; ok
set +e; "$CK" run ACME_DEEPSEEK_API_KEY -- sh -c 'exit 7' >/dev/null; [ $? = 7 ] || fail "exit code 7"; set -e; ok
out=$("$CK" run --no-mask ACME_DEEPSEEK_API_KEY -- sh -c 'echo "$ACME_DEEPSEEK_API_KEY"')
[ "$out" = ds-value-1234567890 ] || fail "--no-mask"; ok

# "run" can be left out; every missing name is reported; a reader that stops early is not an error
out=$("$CK" OPENROUTER_API_KEY -- sh -c 'test "$OPENROUTER_API_KEY" = new-value && echo short')
[ "$out" = short ] || fail "NAME -- CMD"; ok
out=$("$CK" DEEPSEEK_API_KEY=ACME_DEEPSEEK_API_KEY OPENROUTER_API_KEY -- sh -c 'echo "$DEEPSEEK_API_KEY $OPENROUTER_API_KEY"')
[ "$out" = '[copperkey:ACME_DEEPSEEK_API_KEY] [copperkey:OPENROUTER_API_KEY]' ] || fail "several keys: $out"; ok
err=$("$CK" NOPE_ONE_KEY NOPE_TWO_KEY -- true 2>&1) && fail "missing names should fail"; ok
[ "$(echo "$err" | grep -c 'no key named NOPE_')" = 2 ] || fail "all missing names: $err"; ok
err=$("$CK" rnu OPENROUTER_API_KEY -- true 2>&1) && fail "unknown command"; ok
echo "$err" | grep -q 'Did you mean copperkey run' || fail "command suggestion: $err"; ok
set +e; "$CK" OPENROUTER_API_KEY -- "$T" >/dev/null 2>"$T/err"; [ $? = 126 ] || fail "exit code 126"; set -e; ok
grep -q Traceback "$T/err" && fail "traceback: $(cat "$T/err")"; ok
("$CK" OPENROUTER_API_KEY -- yes 2>"$T/err" || true) | head -1 >/dev/null
[ -s "$T/err" ] && fail "closed pipe: $(cat "$T/err")"; ok

err=$("$CK" run X_KEY=NOPE_ONE_KEY X_KEY=OPENROUTER_API_KEY -- true 2>&1) && fail "one variable, two keys"; ok
echo "$err" | grep -q 'X_KEY is given two keys' || fail "two keys message: $err"; ok

# .copperkey manifest, found in a parent directory
mkdir -p "$T/proj/sub"
printf '# keys for proj\nOPENROUTER_API_KEY\nDEEPSEEK_API_KEY=ACME_DEEPSEEK_API_KEY\n' > "$T/proj/.copperkey"
out=$(cd "$T/proj/sub" && "$CK" run -- sh -c 'test -n "$OPENROUTER_API_KEY" && test -n "$DEEPSEEK_API_KEY" && echo both')
[ "$out" = both ] || fail "manifest run"; ok
out=$(cd "$T/proj/sub" && "$CK" -- sh -c 'test -n "$DEEPSEEK_API_KEY" && echo short')
[ "$out" = short ] || fail "-- CMD with a manifest"; ok
(cd "$T" && "$CK" run -- true 2>/dev/null) && fail "no manifest should fail"; ok

# last use: names and times only
grep -q OPENROUTER_API_KEY "$T/state/last-used.json" || fail "last use recorded"; ok
grep -q 'new-value\|ds-value' "$T/state/last-used.json" && fail "values in last-used.json"; ok

# protection: recreated with the helper as the only trusted reader
"$CK" edit OPENROUTER_API_KEY --protect >/dev/null
"$CK" ls | grep -q 'OPENROUTER_API_KEY .*(Touch ID)' || fail "ls shows protection"; ok
security dump-keychain -a "$COPPERKEY_KEYCHAIN" | grep -A12 'apikey/OPENROUTER_API_KEY' | grep -q "$T/bin/fake-auth" \
  || fail "access list trusts the helper"; ok
err=$("$CK" get OPENROUTER_API_KEY 2>&1) && fail "protected get without approval"; ok
echo "$err" | grep -q 'not approved' || fail "denied message: $err"; ok
"$CK" edit OPENROUTER_API_KEY --note "edited while protected" >/dev/null
security dump-keychain -a "$COPPERKEY_KEYCHAIN" | grep -A12 'apikey/OPENROUTER_API_KEY' | grep -q "$T/bin/fake-auth" \
  || fail "editing details kept protection"; ok
printf 'protected-new-value' | "$CK" renew OPENROUTER_API_KEY >/dev/null
"$CK" ls openrouter | grep -q '(Touch ID).*edited while protected' || fail "renew protection metadata"; ok
security dump-keychain -a "$COPPERKEY_KEYCHAIN" | grep -A12 'apikey/OPENROUTER_API_KEY' | grep -q "$T/bin/fake-auth" \
  || fail "renew kept access list"; ok
"$CK" get OPENROUTER_API_KEY >/dev/null 2>&1 && fail "protected read after renew"; ok

# long values: up to the security -i line limit, never truncated
long=$(python3 -c 'print(("ck_9;" * 900)[:3850])')
printf '%s\n' "$long" | "$CK" add LONG_COOKIE >/dev/null
[ "$("$CK" get LONG_COOKIE)" = "$long" ] || fail "3850-byte value"; ok
too_long=$(python3 -c 'print("x1" * 2500)')
err=$(printf '%s\n' "$too_long" | "$CK" add LONG_COOKIE --force 2>&1) && fail "over-long value accepted"; ok
echo "$err" | grep -q 'too long' || fail "too-long message: $err"; ok
[ "$("$CK" get LONG_COOKIE)" = "$long" ] || fail "refused write changed the value"; ok
printf '%s\n' "$too_long" | "$CK" add TOO_LONG_PROBE_KEY >/dev/null 2>&1 && fail "over-long new key"; ok
security find-generic-password -s apikey/TOO_LONG_PROBE_KEY >/dev/null 2>&1 && fail "wrote into the login keychain"; ok

# values never reach security's argv
mkdir "$T/shim"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/argv.log"\nexec /usr/bin/security "$@"\n' "$T" > "$T/shim/security"
chmod +x "$T/shim/security"
echo 'sk-argv-probe "q" \b $x' | PATH="$T/shim:$PATH" "$CK" add ARGV_PROBE_KEY >/dev/null
echo 'ck-renew-argv-probe-98765' | PATH="$T/shim:$PATH" "$CK" renew PICK_ALPHA_KEY >/dev/null
grep -q 'ck-renew-argv-probe' "$T/argv.log" && fail "renew passed value in argv"; ok
PATH="$T/shim:$PATH" "$CK" mv ARGV_PROBE_KEY ARGV_PROBE2_KEY >/dev/null
[ "$("$CK" get ARGV_PROBE2_KEY)" = 'sk-argv-probe "q" \b $x' ] || fail "quotes, backslashes, spaces"; ok
grep -q 'sk-argv-probe' "$T/argv.log" && fail "value in security argv"; ok

# non-ASCII values come back as they went in, and so does a value that looks like their hex form
echo 'pässwörd-123456' | "$CK" add UNICODE_PASSWORD >/dev/null
[ "$("$CK" get UNICODE_PASSWORD)" = 'pässwörd-123456' ] || fail "non-ASCII value: $("$CK" get UNICODE_PASSWORD)"; ok
echo '70c3a4737377c3b6' | "$CK" add HEX_TOKEN >/dev/null
[ "$("$CK" get HEX_TOKEN)" = 70c3a4737377c3b6 ] || fail "hex-looking value"; ok

# switching protection never loses the key, whatever goes wrong
echo 'precious-1234567890' | "$CK" add PRECIOUS_KEY >/dev/null
kept() { [ "$("$CK" get PRECIOUS_KEY)" = precious-1234567890 ] || fail "key lost: $1"; ok; }
printf '%s\n' "$too_long" | "$CK" add PRECIOUS_KEY --protect --force >/dev/null 2>&1 && fail "over-long protected value"; kept "long value"
"$CK" edit PRECIOUS_KEY --protect --note "$too_long" 2>/dev/null && fail "over-long protected note"; kept "long note"
err=$(COPPERKEY_AUTH="$T/none" "$CK" edit PRECIOUS_KEY --protect 2>&1) && fail "protected without a helper"; kept "no helper"
echo "$err" | grep -q 'helper is missing' || fail "missing helper message: $err"; ok
mkdir "$T/flaky"  # fails the write that follows the delete, once
cat > "$T/flaky/security" <<EOF
#!/bin/sh
if [ "\$1" = -i ] && [ -e "$T/flaky/deleted" ]; then rm "$T/flaky/deleted"; exit 1; fi
if [ "\$1" = delete-generic-password ] && [ ! -e "$T/flaky/once" ]; then touch "$T/flaky/deleted" "$T/flaky/once"; fi
exec /usr/bin/security "\$@"
EOF
chmod +x "$T/flaky/security"
err=$(PATH="$T/flaky:$PATH" "$CK" edit PRECIOUS_KEY --protect 2>&1) && fail "failed write reported as success"; kept "failed write"
echo "$err" | grep -q 'old key is unchanged' || fail "failed write message: $err"; ok
"$CK" edit PRECIOUS_KEY --protect >/dev/null
"$CK" ls precious | grep -q 'PRECIOUS_KEY .*(Touch ID)' || fail "protect after failures"; ok
"$CK" ls | grep -q COPPERKEY_OLD && fail "backup left behind"; ok

# the temporary copy never takes the name of a key that is already there
echo 'precious-1234567890' | "$CK" add SECOND_KEY >/dev/null
echo 'also-kept-1234567' | "$CK" add SECOND_KEY_COPPERKEY_OLD >/dev/null
"$CK" edit SECOND_KEY --protect >/dev/null
[ "$("$CK" get SECOND_KEY_COPPERKEY_OLD)" = also-kept-1234567 ] || fail "backup overwrote a key"; ok
"$CK" ls | grep -q COPPERKEY_OLD2 && fail "second backup left behind"; ok

# a lookup that fails is not a missing key: nothing is overwritten
mkdir "$T/locked"
cat > "$T/locked/security" <<EOF
#!/bin/sh
case "\$*" in find-generic-password*apikey/ACME_DEEPSEEK_API_KEY*) exit 36;; esac
exec /usr/bin/security "\$@"
EOF
chmod +x "$T/locked/security"
err=$(echo 'overwritten-12345' | PATH="$T/locked:$PATH" "$CK" add ACME_DEEPSEEK_API_KEY 2>&1) && fail "add after a failed lookup"; ok
echo "$err" | grep -q 'cannot read ACME_DEEPSEEK_API_KEY' || fail "failed lookup message: $err"; ok
PATH="$T/locked:$PATH" "$CK" mv UNICODE_PASSWORD ACME_DEEPSEEK_API_KEY 2>/dev/null && fail "mv after a failed lookup"; ok
[ "$("$CK" get ACME_DEEPSEEK_API_KEY)" = ds-value-1234567890 ] || fail "failed lookup overwrote a key"; ok

# value saved, details not: say so
mkdir "$T/half"
cat > "$T/half/security" <<EOF
#!/bin/sh
[ "\$1" = -i ] || exec /usr/bin/security "\$@"
line=\$(cat)
case "\$line" in *'"-G"'*) exit 1;; esac
printf '%s\n' "\$line" | /usr/bin/security -i
EOF
chmod +x "$T/half/security"
err=$(echo 'half-saved-1234567' | PATH="$T/half:$PATH" "$CK" renew HEX_TOKEN 2>&1) && fail "half a save reported as success"; ok
echo "$err" | grep -q 'the new value was saved, but' || fail "half-saved message: $err"; ok
[ "$("$CK" get HEX_TOKEN)" = half-saved-1234567 ] || fail "half-saved value"; ok

# many names at once stay within a small open-file limit
many=$(for i in $(seq 130); do echo "MANY_${i}_KEY"; done)
# shellcheck disable=SC2086
err=$(ulimit -n 100; "$CK" run $many -- true 2>&1) && fail "missing names should fail"; ok
[ "$(echo "$err" | grep -c 'no key named MANY_')" = 130 ] || fail "130 names: $(echo "$err" | tail -1)"; ok

# legacy items (no metadata) still list
security add-generic-password -a "$USER" -s apikey/LEGACY_TOKEN -j "old comment" -w legacy-value "$COPPERKEY_KEYCHAIN"
"$CK" ls legacy | grep -q '^LEGACY_TOKEN  *-  *-  .*old comment$' || fail "legacy item: $("$CK" ls legacy)"; ok

# scan: plaintext keys and references; import leaves .env alone
mkdir -p "$T/repo"
printf 'PORT=3000\nARK_API_KEY="ark-123"\nOPENROUTER_API_KEY=different\nX_TOKEN=$FROM_ENV\n' > "$T/repo/.env"
printf 'ARK_API_KEY=your-key-here\n' > "$T/repo/.env.example"
printf 'copperkey run ACME_DEEPSEEK_API_KEY -- node app.js\n' > "$T/repo/run.sh"
out=$("$CK" scan "$T/repo")
echo "$out" | grep -q '\.env: ARK_API_KEY, OPENROUTER_API_KEY (stored)' || fail "scan plaintext: $out"; ok
echo "$out" | grep -q 'ACME_DEEPSEEK_API_KEY  *.*run.sh' || fail "scan references: $out"; ok
echo "$out" | grep -q 'ark-123\|different' && fail "scan printed a value"; ok
"$CK" scan "$T/repo" --import --yes >/dev/null
[ "$("$CK" get ARK_API_KEY)" = ark-123 ] || fail "scan --import"; ok
[ "$("$CK" get OPENROUTER_API_KEY 2>/dev/null || true)" = different ] && fail "import overwrote a stored key"; ok
grep -q 'ark-123' "$T/repo/.env" || fail "import must not edit .env"; ok

# init: keys leave .env files and MCP configs, and everything keeps working from the keychain
H="$T/home"; C="$T/code"
init() { HOME="$H" "$CK" init "$@"; }
mkdir -p "$H/.codex" "$C/acme/.vscode" "$C/shop" "$C/odd"
cat > "$C/acme/.env" <<'EOF'
# settings
PORT=3000
export INIT_ONE_KEY="one-1234567890"  # main key
INIT_SAME_KEY='same-1234567890'
INIT_BOTH_KEY=acme-both-12345
lower_api_key=lower-1234567890
INIT_ODD_KEY=has#hash-12345
INIT_USED_TOKEN=used-1234567890
URL=https://x/?t=${INIT_USED_TOKEN}
HEX_TOKEN=not-the-stored-one
INIT_MULTI_KEY="-----BEGIN
INIT_INNER_KEY=not-a-variable
-----END"
EOF
chmod 640 "$C/acme/.env"
printf 'INIT_BOTH_KEY=prod-both-12345\nINIT_PROD_KEY=prod-only-12345\n' > "$C/acme/.env.production"
printf 'INIT_BOTH_KEY=shop-both-12345\r\nINIT_SAME_KEY=same-1234567890\r\nLAST=1' > "$C/shop/.env"
printf '# ours\nOTHER_KEY' > "$C/shop/.copperkey"
printf 'INIT_TWO_KEY=first-1234567890\n' > "$C/odd/.env"
printf 'INIT_TWO_KEY=second-1234567890\n' > "$C/odd/.env.local"
printf 'INIT_ONE_KEY=your-key-here\n' > "$C/acme/.env.example"
cat > "$C/acme/.mcp.json" <<'EOF'
{
  "mcpServers": {
    "search": {
      "command": "npx",
      "args": ["-y", "search-mcp"],
      "env": {"INIT_MCP_KEY": "mcp-1234567890", "MODE": "schnell für dich", "INIT_REF_KEY": "${INIT_REF_KEY}"}
    },
    "remote": {"url": "https://x.test/mcp", "headers": {"Authorization": "Bearer remote-1234567890"}}
  }
}
EOF
printf '{"servers": {\n// comment\n"a": {"command": "x", "env": {"INIT_JSONC_KEY": "jsonc-1234567890"}}}}\n' > "$C/acme/.vscode/mcp.json"
printf '{"n": 1, "projects": {"/p": {"mcpServers": {"home": {"command": "sh", "args": ["-c", "echo $INIT_HOME_KEY"], "env": {"INIT_HOME_KEY": "home-1234567890"}}}}}}' > "$H/.claude.json"
printf '[mcp_servers.a]\nenv = { INIT_TOML_KEY = "toml-1234567890" }\nenv_key = "OPENAI_API_KEY"\n' > "$H/.codex/config.toml"
values='one-123\|same-123\|both-12345\|lower-123\|hash-12345\|used-123\|prod-only\|first-123\|second-123\|mcp-123\|remote-123\|jsonc-123\|home-123\|toml-123\|not-the-stored'

# without --yes a script only gets the plan. (security itself creates Library in a new home folder.)
cp -R "$C" "$T/code.before"; cp -R "$H" "$T/home.before"
out=$(init "$C")
diff -r "$C" "$T/code.before" && diff -r -x Library "$H" "$T/home.before" || fail "init preview changed a file"; ok
"$CK" ls | grep -q INIT_ && fail "init preview stored a key"; ok
echo "$out" | grep -q "$values" && fail "init printed a value: $out"; ok
for left in 'lower_api_key (.*upper-case' 'INIT_ODD_KEY (' 'INIT_USED_TOKEN (another line' 'INIT_MULTI_KEY (.*lines' \
  'odd/.env: INIT_TWO_KEY (' 'odd/.env.local: INIT_TWO_KEY (' 'remote: header Authorization' 'mcp.json: the whole file' \
  'INIT_TOML_KEY (.*TOML'; do
  echo "$out" | grep -q "$left" || fail "init does not report $left: $out"; ok
done
echo "$out" | grep -q 'INIT_INNER_KEY\|INIT_REF_KEY\|: env_key' && fail "init reported something that is not a key: $out"; ok

# when the keychain refuses a write or returns something else, no file changes
mkdir "$T/nowrite" "$T/garble"
cat > "$T/nowrite/security" <<EOF
#!/bin/sh
[ "\$1" = -i ] || exec /usr/bin/security "\$@"
[ -e "$T/nowrite/some" ] && exit 1
touch "$T/nowrite/some"
exec /usr/bin/security -i
EOF
cat > "$T/garble/security" <<EOF
#!/bin/sh
/usr/bin/security "\$@" 2>"$T/garble/err.\$\$"; code=\$?
sed 's/^password: "mcp-/password: "XXX-/' "$T/garble/err.\$\$" >&2
exit \$code
EOF
chmod +x "$T/nowrite/security" "$T/garble/security"
(PATH="$T/nowrite:$PATH" init "$C" --yes >/dev/null 2>&1) && fail "init after a failed save"; ok
diff -r "$C" "$T/code.before" && diff -r -x Library "$H" "$T/home.before" || fail "init changed a file after a failed save"; ok
err=$(PATH="$T/garble:$PATH" init "$C" --yes 2>&1 >/dev/null) && fail "init trusted a wrong value"; ok
echo "$err" | grep -q 'No file was changed' || fail "wrong value message: $err"; ok
diff -r "$C" "$T/code.before" && diff -r -x Library "$H" "$T/home.before" || fail "init changed a file it could not verify"; ok

# the real run picks up the keys the failed ones stored
out=$(init "$C" --yes)
echo "$out" | grep -q "$values" && fail "init printed a value: $out"; ok
grep -r "one-1234567890\|same-1234567890\|both-12345\|prod-only\|mcp-1234567890\|home-1234567890\|not-the-stored" "$C" "$H" \
  && fail "init left plaintext it had moved"; ok
[ "$(sed -n 2p "$C/acme/.env")" = PORT=3000 ] || fail "init changed another line"; ok
[ "$(sed -n 3p "$C/acme/.env")" = '# INIT_ONE_KEY is in the keychain. Run: copperkey -- CMD  # main key' ] || fail "comment: $(cat "$C/acme/.env")"; ok
[ "$(wc -l < "$C/acme/.env")" -eq "$(wc -l < "$T/code.before/acme/.env")" ] || fail "init changed the line count"; ok
python3 -c 'import os,sys; assert os.stat(sys.argv[1]).st_mode & 0o777 == 0o640' "$C/acme/.env" || fail "init changed permissions"; ok
python3 -c 'import sys; d=open(sys.argv[1],"rb").read(); assert d.count(b"\r\n")==2 and d.endswith(b"\nLAST=1"), d' "$C/shop/.env" \
  || fail "init changed line endings"; ok
grep -q 'lower-1234567890' "$C/acme/.env" && grep -q 'has#hash' "$C/acme/.env" && grep -q '^INIT_USED_TOKEN=used' "$C/acme/.env" \
  || fail "init touched a line it reported"; ok
cmp "$C/acme/.vscode/mcp.json" "$T/code.before/acme/.vscode/mcp.json" && diff -r "$C/odd" "$T/code.before/odd" || fail "init touched a reported file"; ok
[ "$("$CK" get HEX_TOKEN)" = half-saved-1234567 ] && [ "$("$CK" get ACME_HEX_TOKEN)" = not-the-stored-one ] || fail "init overwrote a stored key"; ok

# each project gets its own value; a production key never reaches .copperkey
show='echo "$INIT_ONE_KEY $INIT_SAME_KEY $INIT_BOTH_KEY $INIT_PROD_KEY" | tr a-z A-Z'
[ "$(cd "$C/acme" && "$CK" -- sh -c "$show")" = 'ONE-1234567890 SAME-1234567890 ACME-BOTH-12345 ' ] || fail "acme keys"; ok
grep -q '^OTHER_KEY$' "$C/shop/.copperkey" || fail "init broke an existing .copperkey"; ok
[ "$("$CK" get SHOP_INIT_BOTH_KEY)" = shop-both-12345 ] || fail "same variable, another project"; ok
[ "$("$CK" get ACME_PRODUCTION_INIT_BOTH_KEY)" = prod-both-12345 ] || fail "production key name"; ok
grep -q 'copperkey .*INIT_ONE_KEY INIT_SAME_KEY INIT_BOTH_KEY=ACME_PRODUCTION_INIT_BOTH_KEY.* INIT_PROD_KEY -- CMD' "$C/acme/.env.production" || fail "production comment"; ok
grep -q PRODUCTION "$C/acme/.copperkey" && fail "production key in .copperkey"; ok

# MCP servers start through copperkey, and the rest of the config is as it was
python3 - "$C/acme/.mcp.json" "$T/code.before/acme/.mcp.json" <<'EOF' || fail "project MCP config"
import json, sys
new, old = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:])
s = old["mcpServers"]["search"]
del s["env"]["INIT_MCP_KEY"]
s["args"] = ["run", "INIT_MCP_KEY", "--", "npx", *s["args"]]
s["command"] = "copperkey"
assert new == old, new
assert "für" in open(sys.argv[1], encoding="utf-8").read()
EOF
ok
out=$(python3 - "$H/.claude.json" <<'EOF'
import json, subprocess, sys
s = json.load(open(sys.argv[1]))["projects"]["/p"]["mcpServers"]["home"]
assert s["command"].startswith("/") and "env" not in s, s
print(subprocess.run([s["command"], *s["args"]], capture_output=True, text=True).stdout.strip())
EOF
)
[ "$out" = '[copperkey:INIT_HOME_KEY]' ] || fail "home MCP server does not run: $out"; ok

# a second run finds nothing more to do
cp -R "$C" "$T/code.after"
init "$C" --yes | grep -q 'No plaintext keys to move' || fail "init twice"; ok
diff -r "$C" "$T/code.after" || fail "a second init changed files"; ok

# a protected key is never read without a person there; .copperkey names win
mkdir -p "$C/late"
printf 'INIT_ONE_KEY=late-1234567890 # why\nPRECIOUS_KEY=precious-1234567890\n' > "$C/late/.env"
echo 'INIT_ONE_KEY=LATE_ONE_KEY' > "$C/late/.copperkey"
out=$(init "$C/late" --yes)
echo "$out" | grep -q 'PRECIOUS_KEY (.*Touch ID' || fail "protected key: $out"; ok
[ "$("$CK" get LATE_ONE_KEY)" = late-1234567890 ] || fail "name from .copperkey"; ok
[ "$(head -1 "$C/late/.env")" = '# INIT_ONE_KEY is in the keychain. Run: copperkey -- CMD # why' ] || fail "comment kept: $(cat "$C/late/.env")"; ok
[ "$(cat "$C/late/.copperkey")" = 'INIT_ONE_KEY=LATE_ONE_KEY' ] || fail "init repeated a .copperkey line"; ok

# whatever has more than one reading is left as it is, and reported without its value
R="$T/risky"; mkdir -p "$R/a" "$R/b" "$R/c" "$R/d" "$R/e" "$R/f" "$R/g" "$R/h" "$R/i" "$R/j" "$R/k" "$R/l"
touch "$T/shared-manifest"; ln -s "$T/shared-manifest" "$R/a/.copperkey"
echo 'RISK_LINK_KEY=risk-1234567890' > "$R/a/.env"
cat > "$R/b/.envrc" <<'EOF'
export RISK_SEMI_KEY=risk-1234567890;PORT=9000
export RISK_TWICE_KEY=risk-1234567890
export RISK_TWICE_KEY=risk#1234567890
if true; then
  export RISK_BLOCK_KEY=risk-1234567890
fi
export MESSAGE="first \"quoted\" line
RISK_INNER_KEY=risk-1234567890
last"
EOF
printf 'cat <<X\nRISK_HEREDOC_KEY=risk-1234567890\nX\n' > "$R/c/.envrc"
echo '{"mcpServers": {"a": {"command": "x", "env": {"RISK_DUP_KEY": "risk-1234567890", "RISK_DUP_KEY": "risk-2234567890"}}}}' > "$R/d/.mcp.json"
echo '{"n": 1e400, "mcpServers": {"a": {"command": "x", "env": {"RISK_INF_KEY": "risk-1234567890"}}}}' > "$R/e/.mcp.json"
echo 'RISK_TARGET_KEY=risk-1234567890' > "$R/g/.env"; touch "$R/g/.copperkey"; ln -s ../g/.copperkey "$R/i/.copperkey"
cat > "$R/i/.env" <<'EOF'
RISK_NOTE_KEY=risk-1234567890 # was RISK_NOTE_KEY=risk-2234567890
#RISK_COMMENT_KEY=risk-1234567890
RISK_BRACE_KEY=risk{1,2}234567890
export RISK_PAIR_KEY=risk-1234567890
export OTHER=ok RISK_PAIR_KEY=risk-2234567890
MESSAGE="one ""two \"x\" y
RISK_QUOTE_KEY=risk-1234567890
END=z"
EOF
echo 'RISK_SOURCE_KEY=risk-1234567890' > "$R/j/.env"; ln -s ../j/.env "$R/k/.env"
printf 'if true; then\nexport RISK_SCRIPT_KEY=risk-1234567890\nfi\n' | tee "$R/j/.env.sh" > "$R/j/.env.setup"
printf 'RISK_CR_KEY=risk-1234567890\r' > "$R/k/.env.cr"
echo 'RISK_HARD_KEY=risk-1234567890' > "$R/l/.env"; touch "$R/l/.copperkey"; ln "$R/l/.copperkey" "$T/hard-manifest"
cat > "$R/l/.env.quotes" <<'EOF'
RISK_EARLY_KEY=risk-1234567890
export COLOR="blue" RISK_EARLY_KEY=risk-2234567890
EOF
echo 'RISK_UPPER_KEY=RISKVALUE1234567890' > "$R/h/.env"; cp "$R/h/.env" "$R/h/.copperkey"
echo 'RISK_PASTED_KEY=risk-1234567890' > "$R/f/.env"; cp "$R/f/.env" "$R/f/.copperkey"
cp -R "$R" "$T/risky.before"
out=$(init "$R" --yes)
diff -r "$R" "$T/risky.before" || fail "init changed something ambiguous"; ok
[ ! -s "$T/shared-manifest" ] || fail "init wrote through a linked .copperkey"; ok
"$CK" ls | grep -q RISK_ && fail "init stored an ambiguous value"; ok
echo "$out" | grep -q '[0-9]234567890' && fail "init printed a value: $out"; ok
for left in LINK SEMI TWICE BLOCK HEREDOC PASTED TARGET NOTE COMMENT BRACE PAIR UPPER SOURCE SCRIPT HARD EARLY; do
  echo "$out" | grep -q "RISK_${left}_KEY (" || fail "init does not report RISK_${left}_KEY: $out"; ok
done
echo "$out" | grep -q 'RISK_QUOTE_KEY\|RISK_INNER_KEY' && fail "init read inside a quoted value: $out"; ok
[ "$(echo "$out" | grep -c 'mcp.json: the whole file')" = 2 ] || fail "ambiguous JSON: $out"; ok
# a name another project's .copperkey asks for is not given to someone else's value
N="$T/names"; mkdir -p "$N/app/prod"
echo 'NAMES_PAY_TOKEN=parent-1234567890' > "$N/.env"
echo 'NAMES_API_KEY=child-1234567890' > "$N/app/.env"
echo 'NAMES_API_KEY=NAMES_PAY_TOKEN' > "$N/app/.copperkey"
echo 'NAMES_PROD_KEY=prodn-1234567890' > "$N/app/prod/.env.production"
echo 'NAMES_LOCAL_KEY=local-1234567890' > "$N/app/prod/.env.production.local"
init "$N" --yes >/dev/null
[ "$("$CK" get NAMES_PAY_TOKEN)" = child-1234567890 ] || fail "a .copperkey name went to another project's value"; ok
[ "$(cd "$N" && "$CK" --no-mask -- sh -c 'echo $NAMES_PAY_TOKEN')" = parent-1234567890 ] || fail "parent project's key"; ok
grep -q 'copperkey NAMES_API_KEY=NAMES_PAY_TOKEN NAMES_PROD_KEY NAMES_LOCAL_KEY -- CMD' "$N/app/prod/.env.production" \
  || fail "command for a mode: $(cat "$N/app/prod/.env.production")"; ok
# a second run knows what the first one moved, so a production command never falls back to a development key
W="$T/twice"; mkdir -p "$W/sub"
echo 'TWICE_API_KEY=devel-1234567890' > "$W/.env"
echo 'TWICE_API_KEY=produ-1234567890' > "$W/.env.production"
echo 'TWICE_SUB_KEY=subpr-1234567890' > "$W/sub/.env.production"
init "$W" --yes >/dev/null
grep -q 'copperkey TWICE_API_KEY=TWICE_TWICE_API_KEY TWICE_SUB_KEY -- CMD' "$W/sub/.env.production" || fail "inherited names: $(cat "$W/sub/.env.production")"; ok
echo 'TWICE_DB_PASSWORD=pass-1234567890' >> "$W/.env.production"
init "$W" --yes >/dev/null
[ "$(grep -c 'Run: copperkey TWICE_API_KEY=TWICE_PRODUCTION_TWICE_API_KEY TWICE_DB_PASSWORD -- CMD$' "$W/.env.production")" = 2 ] \
  || fail "second run: $(cat "$W/.env.production")"; ok

# a key left in a mode's file is not replaced by the development key of the same name
L="$T/left"; mkdir -p "$L"
echo 'LEFT_API_KEY=devel-1234567890' > "$L/.env"
printf '%s\n' 'LEFT_API_KEY=produ-12345$67890' 'LEFT_DB_PASSWORD=dbpas-1234567890' > "$L/.env.production"
printf '%s\n' 'LEFT_API_KEY=stage-1234567890' > "$L/.env.staging"
printf '%s\n' 'LEFT_API_KEY=local-12345$67890' > "$L/.env.staging.local"
init "$L" --yes >/dev/null
grep -qxF 'LEFT_API_KEY=produ-12345$67890' "$L/.env.production" || fail "changed a value it cannot move"; ok
grep -q 'Run: copperkey LEFT_DB_PASSWORD -- CMD$' "$L/.env.production" || fail "development key in a production command: $(cat "$L/.env.production")"; ok
grep -q 'Run: copperkey LEFT_API_KEY=LEFT_STAGING_LEFT_API_KEY -- CMD$' "$L/.env.staging" || fail "command without names: $(cat "$L/.env.staging")"; ok

# a name an MCP server already asks for is not given to another project's value
mkdir -p "$W/mcp" "$W/store"
echo '{"mcpServers": {"a": {"command": "copperkey", "args": ["run", "X_KEY=TWICE_MCP_KEY", "--", "x"]}}}' > "$W/mcp/.mcp.json"
echo 'TWICE_MCP_KEY=store-1234567890' > "$W/store/.env.production"
init "$W" --yes >/dev/null
"$CK" get TWICE_MCP_KEY >/dev/null 2>&1 && fail "init took a name an MCP server asks for"; ok
[ "$("$CK" get STORE_PRODUCTION_TWICE_MCP_KEY)" = store-1234567890 ] || fail "name next to an MCP server"; ok
echo 'sk-ant-api03-XY' | "$CK" add SHORTER_PREFIXED_KEY | grep -q 'XY' && fail "hint of a very short key"; ok
echo 'sk-ant-api03-ABCD' | "$CK" add SHORT_PREFIXED_KEY | grep -q 'CD' && fail "hint shows the private part"; ok
echo 'sk-ant-api03-XYZ' | "$CK" add SHORT_PREFIXED_KEY --force | grep -q 'YZ' && fail "hint shows the whole value"; ok
HOME="$H" python3 "$ROOT/tests/terminal.py" "$CK" "$T" init || fail "init in a terminal"; ok

echo "ok ($pass checks)"
