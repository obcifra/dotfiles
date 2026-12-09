![CI](https://github.com/obcifra/dotfiles/workflows/CI/badge.svg)
![ShellCheck](https://github.com/obcifra/dotfiles/workflows/ShellCheck/badge.svg)
![Vint](https://github.com/obcifra/dotfiles/workflows/Vint/badge.svg)

# Setup

## 1. Clone and Run Setup
```bash
git clone https://github.com/obcifra/dotfiles.git
dotfiles/setup.sh $HOME
```

`setup.sh` links helper commands, including `play`, into `~/.local/bin`.

## 2. Install Essential Tools
Playbooks are run with `play` (`tools/play.sh`), which runs Ansible through
`uvx`; never call `ansible-playbook` directly. Playbook names are resolved
against `playbook/`, so `play` works from any directory.

```bash
# Only if uvx is not installed yet: fetch a pinned, checksummed uv/uvx
# into ~/.local/bootstrap (Linux x86_64 only)
play --bootstrap

# Install uv and Python permanently (removes the bootstrap copy)
play playbook-getpython.yml
```

## 3. Install Optional Tools
```bash
play playbook-getctags.yml
play playbook-getneovim.yml
play playbook-getnodejs.yml

# npm-based tools also install Node.js if it is missing
play playbook-getpi.yml
```

Use `play -c <file>` for a dry run and `play -h` for all options. See
`playbook/` for the full list of playbooks.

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

# Uninstall
```bash
dotfiles/setup.sh -u $HOME
```
