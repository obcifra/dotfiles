![CI](https://github.com/obcifra/dotfiles/workflows/CI/badge.svg)
![ShellCheck](https://github.com/obcifra/dotfiles/workflows/ShellCheck/badge.svg)
![Vint](https://github.com/obcifra/dotfiles/workflows/Vint/badge.svg)

# Setup

## 1. Clone and Run Setup
`setup.sh` links helper commands, including `play`, into `~/.local/bin`.

```bash
git clone https://github.com/obcifra/dotfiles.git
dotfiles/setup.sh $HOME
```

## 2. Bootstrap Playbooks
If `uvx` is not yet installed, fetch a pinned, checksummed `uv/uvx` version.

```bash
# Bootstrap uv/uvx into ~/.local/bootstrap (Linux and macOS, x86_64 and ARM)
# Does nothing if uvx is already installed
play --bootstrap
```

Call playbooks using `play`; never call `ansible-playbook` directly.
Use `play -c <file>` for a dry run and `play -h` for all options.
`play` resolves playbook names from `playbook/`; it works from any directory.
See `playbook/` for the full list of playbooks.

## 3. Install Environments
Install python and node; most other playbooks require these.

```bash
play playbook-getpython.yml # Also replaces bootstrapped uv/uvx
play playbook-getnodejs.yml

# npm-based tools also install Node.js if it is missing
play playbook-getpi.yml
```

## 4. Install User Tools
Install user tools using playbooks.

```bash
play playbook-getpass.yml
play playbook-getgh.yml
play playbook-getneovim.yml
play playbook-getopenspec.yml
play playbook-getclaude.yml
play playbook-getpi.yml
```

`playbook-getpi.yml` also installs several pi packages:
- `pi-context`
- `pi-subagents` 
- `pi-claude-code` (when Claude Code is already installed)

Pi and its packages are unpinned.
The playbook installs the latest, when missing; deferring to `pi update`.
`setup.sh` shares one configuration from `agents/` between pi and Claude Code:

| Source               | pi                              | Claude Code                    |
| -------------------- | ------------------------------- | ------------------------------ |
| `agents/AGENTS.md`   | `~/.pi/agent/AGENTS.md`         | `~/.claude/CLAUDE.md`          |
| `agents/skills/`     | `~/.agents/skills/`             | `~/.claude/skills/`            |
| `agents/agents/`     | `~/.pi/agent/agents/`           | (pi format; not linked)        |

Claude Code syncs claude.ai skills into `agents/skills/synced/`.
This folder is ignored by git.

# How-To

## Install Vim Plugins
```bash
# Vim
vim +'PlugInstall --sync' +qa

# Neovim
nvim --headless +PlugInstall +qall
```

## Add Personal Public Key
```bash
# Manual
gpg --import <public_key>.asc

# Keyserver
gpg --recv $KEYID

gpg --edit-key $KEYID
gpg --card-status
```

## Add GitHub Public Key
```bash
curl https://github.com/web-flow.gpg | gpg --import
gpg --edit-key noreply@github.com trust quit
```

## Create Git-based Encrypted Vault
```bash
pass init $GPG_KEYID
cd $HOME/.password-store
git init && git config user.email "me@email.domain"
remote add origin git@github.com:me/vault.git
```

# Testing
```bash
./test.sh                     # Run every tests/test-*.sh
./test.sh gpg play            # Run only tests/test-gpg.sh and tests/test-play.sh
tests/test-gpg.sh             # The same tests also run on their own

# Also download uv for every platform, run this one's, dry-run getpython
BOOTSTRAP_TEST_NETWORK=1 tests/test-bootstrap-uv.sh
```

Each test uses its own scratch directory and depends on no other. To add one,
create an executable `tests/test-<name>.sh` that sources `tests/lib.sh`;
`test.sh` finds it by name. Tests for one command go in its own file, checks
common to all commands in `tests/test-cli.sh`.

`tests/test-bootstrap-uv.sh` fakes `uname`, so any machine checks the release and
checksum of all four platforms. For macOS it also mocks the system's commands:
only those a Mac has, without GNU options. CI runs on Linux only (x86_64 and
ARM): the macOS uv is downloaded, verified and installed there, but never run.
Run `./test.sh` on a Mac to check the configs and commands with its real shells
and tools.

# Uninstall
```bash
dotfiles/setup.sh -u $HOME
```
