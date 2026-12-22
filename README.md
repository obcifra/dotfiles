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
# Bootstrap uv/uvx into ~/.local/bootstrap (Linux and macOS, x86_64 only)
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
`test.sh` installs the dotfiles into a scratch prefix and checks every config
and linked command; `.github/scripts/install-test-deps.sh` installs what it
needs (on macOS, `tmux`, `jq` and `gnupg` via Homebrew; `play` itself does
not use Homebrew). CI (`.github/workflows/main.yml`) runs it on Debian, Ubuntu, Rocky
Linux and macOS (Apple Silicon).

Intel Macs (Darwin x86_64) are tested on the Apple Silicon runner under
Rosetta 2, because GitHub is retiring its Intel macOS runners. That job also
runs `play --bootstrap` and `play -c playbook-getpython.yml`, so the Intel uv
download is exercised. It does not cover macOS older than 13, or differences
between Rosetta and real Intel hardware. Apple plans to keep Rosetta 2 only
through macOS 27.

# Uninstall
```bash
dotfiles/setup.sh -u $HOME
```
