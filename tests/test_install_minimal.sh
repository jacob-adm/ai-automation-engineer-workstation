#!/usr/bin/env bash
# Installs the minimal profile into an empty home folder and checks what the README
# promises for it: the config files are linked, the workstation program is installed
# and runs, a second run changes nothing, and replaced files are backed up.
# Needs Rust. Runs on macOS and Linux and writes only below a temporary folder and
# target/ in this repository.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK:?}"' EXIT
pass() { echo "  [PASS] $*"; }
fail() { echo "  [FAIL] $*"; exit 1; }

# Rust keeps its own folders; everything else sees only the temporary home.
export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}" RUSTUP_HOME="${RUSTUP_HOME:-$HOME/.rustup}"
unset DOTFILES_ROOT
CARGO_DIR="$(dirname "$(command -v cargo)")"
export HOME="$WORK/home"
# The shell settings start the pueue daemon when it is installed and does not answer. This
# stand-in answers, so the test leaves no daemon behind.
mkdir "$WORK/stub"
printf '#!/bin/sh\nexit 0\n' > "$WORK/stub/pueue"
chmod +x "$WORK/stub/pueue"
export PATH="$HOME/.local/bin:$WORK/stub:$CARGO_DIR:/usr/bin:/bin:/usr/sbin:/sbin"
mkdir "$HOME"
echo "# my own settings" > "$HOME/.bashrc"

# Installed through a link to the repository, as with ~/.dotfiles
ln -s "$ROOT" "$WORK/clone"
ROOT="$WORK/clone"
OUT="$(bash "$ROOT/install.sh" -y --profile minimal 2>&1)" || fail "install.sh stopped: $OUT"
[[ "$OUT" == *"Setup Completed Successfully"* ]] || fail "no success message: $OUT"
[[ "$OUT" != *"[ERR]"* ]] || fail "a link failed: $OUT"
pass "the minimal profile installs with $(bash --version | head -1)"

for link in .bashrc .bash_aliases .gitconfig .npmrc .tmux.conf .config/uv/uv.toml .ai_automation.sh \
    .claude/settings.json .bash_aliases.d/ai.sh .local/bin/secret-run .local/bin/doctor; do
    [ -L "$HOME/$link" ] && [ -e "$HOME/$link" ] || fail "$link is not a working link"
done
broken="$(find "$HOME" -type l ! -exec test -e {} \; -print)"
[ -z "$broken" ] || fail "broken links: $broken"
pass "$(find "$HOME" -type l | wc -l | tr -d ' ') links, none broken"

grep -qx "# my own settings" "$HOME"/.dotfiles_backup/*/.bashrc || fail "the replaced .bashrc has no backup"
pass "the replaced .bashrc is backed up"

"$HOME/.local/bin/workstation" --help >/dev/null || fail "the program does not start"
printf 'TOKEN=abc123\n' > "$WORK/secret.env"
chmod 600 "$WORK/secret.env"
[ "$(secret-run --env-file "$WORK/secret.env" -- sh -c 'echo "$TOKEN"')" = abc123 ] || fail "secret-run did not pass the key"
[ -z "${TOKEN:-}" ] || fail "the key reached this shell"
[[ "$(sysinfo)" == *"OS:"*"Memory:"* ]] || fail "sysinfo shows no system"
pass "workstation, secret-run and sysinfo run"

git init -q -b main "$WORK/repo"
cd "$WORK/repo"
git -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m start
agent-worktree new trial >/dev/null 2>&1 && [ -d .worktrees/trial ] || fail "agent-worktree made no worktree"
agent-worktree remove trial >/dev/null && [ ! -d .worktrees/trial ] || fail "agent-worktree left its worktree"
pass "agent-worktree makes and removes a worktree"

READY="$(bash -ic 'type agent-stop >/dev/null && agent-stop >/dev/null && ! agent-guard-check t >/dev/null 2>&1 && agent-resume >/dev/null && [ -n "$UV_EXCLUDE_NEWER" ] && echo ready' 2>"$WORK/err")" \
    || fail "the shell settings do not load: $(cat "$WORK/err")"
[[ "$READY" == *ready* ]] || fail "the shell settings do not load: $READY"
# A shell without a terminal says so itself; anything else is ours.
noise="$(grep -vE 'job control|ioctl|process group' "$WORK/err" || true)"
[ -z "$noise" ] || fail "the shell prints errors when it starts: $noise"
pass "the shell settings load, and the stop switch works"

OUT="$(bash "$ROOT/install.sh" -y --profile minimal 2>&1)" || fail "the second run stopped: $OUT"
[[ "$OUT" == *" 0 new links created"* ]] || fail "the second run changed links: $OUT"
pass "a second run, started in another folder, changes no link"

# doctor also names tools that this profile does not install, so its exit code is not checked.
rm "$HOME/.npmrc"
doctor --fix > "$WORK/doctor" 2>&1 || true
[ -L "$HOME/.npmrc" ] && [ -e "$HOME/.npmrc" ] || fail "doctor --fix, started in another folder, did not restore a link: $(cat "$WORK/doctor")"
pass "doctor --fix, started in another folder, restores a link"
OUT="$(bash "$ROOT/install.sh" -y --profile minimal 2>&1)" || fail "the run after doctor stopped: $OUT"
[[ "$OUT" == *" 0 new links created"* ]] || fail "doctor --fix pointed links at another path: $OUT"
pass "doctor --fix keeps the path that the links were made with"
