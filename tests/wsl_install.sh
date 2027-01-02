#!/usr/bin/env bash
# Installs the full profile in Ubuntu 24.04 under WSL2 the way the README says, as a
# normal user, and runs doctor. Only for a throwaway WSL2 system: it replaces config
# files. Run it as root with the argument 'user' first, which adds the user 'dev'.
set -euo pipefail

[[ "$(uname -r)" == *[Ww][Ss][Ll]2* ]] || { echo "This is not WSL2: $(uname -r)"; exit 1; }

if [ "${1:-}" = user ]; then
    useradd -m -s /bin/bash dev
    echo "dev ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/dev
    exit 0
fi

SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
git config --global --add safe.directory "$SOURCE"
git config --global --add safe.directory "$SOURCE/.git"
git clone -q "$SOURCE" "$HOME/workstation"

# Ubuntu's rustup package, so that no script from the web is run unread
sudo apt-get update -qq
sudo apt-get install -y -qq build-essential rustup
rustup default stable

"$HOME/workstation/install.sh" -y

cd /
bash -ic 'doctor && agent-stop && ! agent-guard-check trial && agent-resume && sysinfo'
