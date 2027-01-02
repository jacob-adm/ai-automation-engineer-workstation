![AI Automation Engineer Workstation](docs/cover_1200x627.jpg)

# AI Automation Engineer Workstation

Sets up an Ubuntu machine for running coding agents, with package quarantine, credential isolation and a separate git worktree for each agent.

A coding agent started from your terminal runs as you. It can read the API keys in your shell, install a package published an hour ago, and edit the same files as another agent. This repository installs shell settings and commands that limit each of these:

- **New packages wait 7 days.** `uv` ignores PyPI releases from the last 7 days, and npm install scripts are off.
- **Keys stay out of the shell.** `secret-run` gives them to one command only.
- **Each agent has its own files.** `agent-worktree` creates a git worktree and branch per task.
- **Agent loops have a stop switch.** `agent-stop` blocks new agent tasks, and checked runs are limited to 30 an hour.

These are settings and wrappers, not a sandbox. The circuit breaker refuses new agent tasks and stops loops that call its check. It does not kill tasks that are already running. The [manual](docs/MANUAL.md) describes what is and is not protected.

## Where to run it

| You want to | Run it on | Command | What changes on your machine |
| :--- | :--- | :--- | :--- |
| **Try it first** | Any Mac, Linux or Windows (WSL2) machine with Docker | `./tests/sandbox.sh` | Nothing. It opens a throwaway Ubuntu 24.04 container that is deleted when you exit. |
| **Use it every day** | Ubuntu 22.04 or 24.04 on a PC, a VM, WSL2 or a cloud server | `./install.sh` | Installs packages with `apt` (needs `sudo`) and replaces your config files for bash, git, tmux and other tools. Existing files are backed up to `~/.dotfiles_backup/` first. |
| **Use it on a cloud GPU server** | An Ubuntu pod (RunPod, Lambda Labs, Hetzner), including as `root` | `./install.sh --profile cloud` | Same as above, for a headless server. |
| **Use it on a Mac** | macOS | `./install.sh --profile minimal` | Links the config files, then builds the `workstation` program with Rust and installs it to `~/.local/bin`. It installs no packages, because that step uses `apt`. |

On a Mac, run `bash` first in each terminal where you want the shell settings and the stop switch. A Mac terminal starts `zsh`, which does not read them. `doctor` reports `direnv`, `pueue` and other tools as missing until you install them yourself.

`./install.sh --dry-run` shows what would be linked and backed up without changing anything.

## Requirements

- `git` and `bash`.
- Rust 1.85 or later with `cargo`, from [rustup.rs](https://rustup.rs). Ubuntu's own `cargo` package is older. The installer builds a Rust program that links the config files and runs `secret-run`, `agent-worktree`, `doctor`, `ensure-docker` and `sysinfo`. Without it `./install.sh` stops before it changes anything, with every profile. The sandbox does not need it.
- Docker, only for the sandbox and the test suite.
- No special hardware. Agents that use cloud models run on an ordinary laptop. Local models need the memory or GPU that the model calls for.

## Install

```bash
git clone https://github.com/jacob-adm/ai-automation-engineer-workstation.git
cd ai-automation-engineer-workstation
./install.sh
source ~/.bashrc
doctor
```

`./install.sh -y` runs without prompts. `doctor` runs 53 checks on the links, tools and security settings, and `doctor --fix` re-creates broken links.

## Commands

### Package quarantine

There is no command to run. The shell sets `UV_EXCLUDE_NEWER` to 7 days ago, `.npmrc` sets `ignore-scripts=true`, and `UV_MALWARE_CHECK=1` makes `uv` check locked packages against the known-malware advisories in OSV. The malware check is a `uv` preview feature and does not cover CVEs.

### Credentials

```bash
secret-run -- python eval_model.py
secret-run --env-file ~/.secrets/custom.env -- pytest tests/
secret-run --strict -- python script.py   # ignores ./.env, for repositories you do not trust
```

Keys such as `OPENAI_API_KEY` and `ANTHROPIC_API_KEY` stay out of `~/.bashrc`. For keys that belong to one project, copy `config/templates/.envrc.template` and use `direnv`. Private settings for one machine go in `~/.dotfiles.local`.

### Worktrees

```bash
agent-worktree new auth-refactor      # .worktrees/auth-refactor on branch agent/auth-refactor
agent-worktree list
agent-worktree merge auth-refactor    # merges into the current branch and removes the worktree
agent-worktree remove auth-refactor
agent-worktree clean                  # removes stale worktree references
```

### Circuit breaker

```bash
agent-status          # limits, runs in the last hour and trace count
agent-stop            # creates ~/.agent_stop
agent-resume          # clears it
```

Call `agent-guard-check` at the start of an agent loop. It refuses to continue after `agent-stop`, or after 30 runs in an hour (`AUTO_AGENT_MAX_PER_HOUR`). Traces are kept in `~/.local/state/agent-traces/traces.log`.

### Task queue

```bash
jexp python eval.py          # 'experiments' queue, 2 jobs at a time
jagent bash run_harness.sh   # 'agents' queue, 4 jobs at a time
jls                          # status
jfollow <id>                 # live output
jlog <id>                    # full log
jkill <id>                   # cancel
```

The queue is [pueue](https://github.com/Nukesor/pueue).

### Other commands

| Command | What it does |
| :--- | :--- |
| `pr-checkout 42` | Checks out a pull request. With `--worktree` it goes into `.worktrees/pr-42` |
| `gha-failed-logs` | Shows the logs of failed GitHub Actions steps |
| `check-mcp-logs` | Shows MCP server logs. `--tail` follows them |
| `ensure-docker` | Checks the Docker service and restarts it if it does not respond |
| `sysinfo` | Summarises hardware, memory, GPU, disk and network |
| `dotfiles-update` | Pulls this repository, refreshes the links, updates `uv` and runs `doctor --fix` |

## Agent configuration

- `config/agents/AGENTS.md` tells agents about the commands above. It is linked to `~/.claude/CLAUDE.md` and used by OpenCode.
- `config/claude/settings.json` denies Claude Code's file tools access to `~/.secrets`, `.env` files, worktrees, virtual environments and `node_modules`.
- `config/mcp/mcp.json` configures MCP servers for the filesystem, git and web fetch.

Shell aliases are in `config/bash/aliases.d/`. Your own go in `~/.bash_aliases.local`.

## Tests

```bash
./tests/run_tests.sh
```

This builds an Ubuntu 24.04 container, installs everything in it and checks it in 17 stages. `UBUNTU_VERSION=22.04 ./tests/run_tests.sh` does the same on Ubuntu 22.04. CI runs the suite on both versions, on x86-64 and ARM64, on every pull request. It runs the Rust tests on Ubuntu 22.04, 24.04 and 26.04, on ARM64 Ubuntu and on Apple silicon and Intel Macs. `tests/test_install_minimal.sh` installs the minimal profile into an empty home folder, on both kinds of Mac and on ARM64 Ubuntu. The full install also runs in Ubuntu 24.04 under WSL2. [Test receipts](docs/TEST_RECEIPTS.md) has the recorded output.

## Documentation

- [Quick start](docs/QUICK-START.md), a 30-minute walkthrough.
- [Manual](docs/MANUAL.md), with the threat model and how each part works.
- [Diagrams](docs/DIAGRAMS.md).
- [Contributing](CONTRIBUTING.md), with branch names, commit style and pull requests.

## Acknowledgements

This repository draws on these projects:

- [yulonglin/dotfiles](https://github.com/yulonglin/dotfiles) for agent guardrails, circuit breakers, package quarantine, credential isolation and `pueue` queues.
- [atxtechbro/dotfiles](https://github.com/atxtechbro/dotfiles) for the shared MCP configuration, MCP logs, the Docker check and pull request review.
- [jplhughes/dotfiles](https://github.com/jplhughes/dotfiles) and [drmowinckels/dotfiles](https://github.com/drmowinckels/dotfiles) for the modular shell configuration.

## License

Apache-2.0; see [LICENSE](LICENSE). Releases up to and including v1.0.3 were published under the MIT license and remain available under it.

## Author

Jacob Adm is an AI Automation Engineer currently focusing on enterprise autonomous agent orchestration, deterministic runtime architectures, and high-assurance multi-agent systems. Follow for more deep dives on systems engineering with autonomous AI: [linkedin.com/in/jacobadm](https://www.linkedin.com/in/jacobadm)
