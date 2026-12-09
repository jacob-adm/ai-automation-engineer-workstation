#!/usr/bin/env bash
# Checks that install.sh stops before any change when the workstation program is
# missing and cannot be built, and that bootstrap.sh installs only a download whose
# checksum matches. Uses stub commands, so it needs no network, Rust or Docker.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK:?}"' EXIT
pass() { echo "  [PASS] $*"; }
fail() { echo "  [FAIL] $*"; exit 1; }

# A copy without target/, so a local build is not found.
mkdir -p "$WORK/repo" "$WORK/stub" "$WORK/empty"
(cd "$ROOT" && tar -cf - --exclude=./target --exclude=./.git --exclude=./.worktrees .) | tar -xf - -C "$WORK/repo"

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$WORK/stub/$1"; chmod +x "$WORK/stub/$1"; }

run_install() {
    FAKE_HOME="$(mktemp -d "$WORK/home.XXXXXX")"
    set +e
    OUT="$(env HOME="$FAKE_HOME" PATH="$WORK/stub:/usr/bin:/bin" bash "$WORK/repo/install.sh" -y --force-root "$@" 2>&1)"
    CODE=$?
    set -e
}

expect_refusal() {
    local what="$1"; shift
    run_install "$@"
    [ "$CODE" -ne 0 ] || fail "$what: exit 0"
    [[ "$OUT" == *"Rust 1.85 or later is required"* ]] || fail "$what: the message does not name the requirement: $OUT"
    [ -z "$(ls -A "$FAKE_HOME")" ] || fail "$what: files were created"
    [[ "$OUT" != *"Step 1"* ]] || fail "$what: the package step ran"
    pass "$what"
}

# The minimal profile and the dry run come first: they never install packages, so this
# test is safe to run against an installer without the check.
stub cargo 'exit 127'
expect_refusal "no cargo, minimal profile" --profile minimal
expect_refusal "no cargo, dry run" --dry-run
expect_refusal "no cargo, full profile"
expect_refusal "no cargo, cloud profile" --profile cloud
stub cargo 'echo "cargo 1.75.0"'
expect_refusal "cargo 1.75, the Ubuntu package" --profile minimal
stub cargo 'echo "cargo 1.84.1 (abc 2025-01-01)"'
expect_refusal "cargo 1.84" --profile minimal

stub cargo 'case "$1" in --version) echo "cargo 1.85.0";; *) echo "stub build error" >&2; exit 101;; esac'
run_install --profile minimal
[ "$CODE" -ne 0 ] && [[ "$OUT" == *"stub build error"* && "$OUT" != *"Setup Completed"* ]] \
    || fail "a failed build must show the error and exit non-zero: $OUT"
pass "failed build shows the error and is not reported as success"

# bootstrap.sh with a stub download
stub uname 'case "$1" in -s) echo Linux;; -m) echo x86_64;; esac'
printf '#!/bin/sh\necho "linked $*"\n' > "$WORK/asset"
if command -v sha256sum >/dev/null 2>&1; then
    SUM="$(sha256sum < "$WORK/asset" | awk '{print $1}')"
else
    SUM="$(shasum -a 256 < "$WORK/asset" | awk '{print $1}')"
fi
stub curl "echo \"\$2\" >> '$WORK/urls'
case \"\$2\" in *.sha256) cat '$WORK/sum' > \"\$4\";; *) cat '$WORK/asset' > \"\$4\";; esac"
run_bootstrap() {
    FAKE_HOME="$(mktemp -d "$WORK/home.XXXXXX")"
    : > "$WORK/urls"
    set +e
    OUT="$(cd "$WORK/empty" && env HOME="$FAKE_HOME" PATH="$WORK/stub:/usr/bin:/bin" "$@" sh "$ROOT/bootstrap.sh" 2>&1)"
    CODE=$?
    set -e
}
BASE="https://github.com/jacob-adm/ai-automation-engineer-workstation/releases"
NAME="workstation-x86_64-unknown-linux-musl"
echo "$SUM  $NAME" > "$WORK/sum"
run_bootstrap
[ "$CODE" -eq 0 ] && [[ "$OUT" == *"linked links"* ]] || fail "bootstrap with a matching checksum: $OUT"
[ "$(head -1 "$WORK/urls")" = "$BASE/latest/download/$NAME" ] || fail "latest URL: $(head -1 "$WORK/urls")"
run_bootstrap WORKSTATION_VERSION=v9.9.9
[ "$(head -1 "$WORK/urls")" = "$BASE/download/v9.9.9/$NAME" ] || fail "version URL: $(head -1 "$WORK/urls")"
pass "bootstrap uses the repository's release URLs"
echo "0000  $NAME" > "$WORK/sum"
run_bootstrap
[ "$CODE" -ne 0 ] && [ ! -e "$FAKE_HOME/.local/bin/workstation" ] || fail "bootstrap installed a download with a wrong checksum"
pass "bootstrap refuses a wrong checksum"
