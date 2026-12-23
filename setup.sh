#!/bin/sh
# Links the dotfiles into a prefix directory, or removes them with -u.
# POSIX sh, so it runs unchanged on Linux and macOS. Functions with a ( ) body
# run in a subshell, so their variables stay local.
set -eu
unset CDPATH # It would make cd search elsewhere and print the result.

PROG="${0##*/}"
DOTFILES_ROOT="$(cd "$(dirname "$0")" && pwd)"

# Load common script functions and variables
# shellcheck disable=SC1091
. "${DOTFILES_ROOT}/tools/common.sh"

usage() {
  cat <<USAGE
Usage: ${PROG} [-h|--help] [-u|--uninstall] <prefix>

Options:
  -h, --help       Show this help message
  -u, --uninstall  Uninstall instead of install

Arguments:
  <prefix>  Required. Path to install/uninstall to/from.
USAGE
}

die() {
  printf '%s: %s\n' "$PROG" "$*" >&2
  exit 1
}

usage_error() {
  printf '%s: %s\n' "$PROG" "$*" >&2
  usage >&2
  exit 2
}

# Creates symlinks to dotfiles in the prefix directory.
# Backs up any existing file or directory with a ".old" suffix.
syminstall() (
  source="$1"
  prefix="$2"
  target="$3"

  if [ -L "${prefix}/${target}" ]; then
    ln -sfn "${DOTFILES_ROOT}/${source}" "${prefix}/${target}"
  else
    if [ -e "${prefix}/${target}" ]; then
      mv "${prefix}/${target}" "${prefix}/${target}.old"
      print_success "Create backup of ${prefix}/${target}"
    fi
    ln -s "${DOTFILES_ROOT}/${source}" "${prefix}/${target}"
  fi
  print_success "Create link ${prefix}/${target}"
)

# Removes symlinks to dotfiles in the prefix directory.
# Restores any backup with a ".old" suffix.
symremove() (
  source="$1"
  prefix="$2"
  target="$3"

  if [ -L "${prefix}/${target}" ]; then
    rm "${prefix}/${target}"
    print_success "Remove link ${prefix}/${target}"
  fi

  # Restore any ".old" dotfiles
  if [ -e "${prefix}/${target}.old" ] && [ ! -e "${prefix}/${target}" ]; then
    mv "${prefix}/${target}.old" "${prefix}/${target}"
    print_success "Restore backup of ${prefix}/${target}"
  fi
)

# Convenience function to install dotfiles.
dotinstall() (
  source="$1"
  prefix="$2"
  target=".${source#*.}"

  syminstall "$source" "$prefix" "$target"
)

# Convenience function to remove dotfiles.
dotremove() (
  source="$1"
  prefix="$2"
  target=".${source#*.}"

  symremove "$source" "$prefix" "$target"
)

# Commands linked into <prefix>/.local/bin as whitespace-separated
# "source:name" pairs.
BIN_LINKS="
  tools/play.sh:play
  tools/new-session.sh:new-session
  tools/devcontainer.sh:devcontainer
  tools/gpg-encrypt.sh:gpg-encrypt
  tools/gpg-decrypt.sh:gpg-decrypt
  tools/gpg-sign.sh:gpg-sign
"

uninstall() (
  prefix="$1"
  print_status "Uninstalling from $prefix..."

  # Commands
  for link in ${BIN_LINKS}; do
    symremove "${link%%:*}" "${prefix}/.local/bin" "${link#*:}"
  done

  # Bash
  dotremove "bash/common.bash_profile" "$prefix" # .bash_profile
  dotremove "bash/common.bashrc"       "$prefix" # .bashrc
  dotremove "other/common.inputrc"     "$prefix" # .inputrc

  # Git
  dotremove "git/common.gitconfig"     "$prefix" # .gitconfig

  # Tmux
  dotremove "tmux/common.tmux.conf"    "$prefix" # .tmux.conf

  # Vim
  dotremove "vim/common.vimrc"         "$prefix" # .vimrc
  dotremove "vim/common.vim"           "$prefix" # .vim

  # Neovim
  rm -f "${prefix}/.config/nvim/init.vim"
  print_success "Remove ${prefix}/.config/nvim/init.vim"

  # zsh
  dotremove "zsh/common.zshrc"         "$prefix" # .zshrc

  # Mutt
  dotremove "mutt/common.muttrc"       "$prefix" # .muttrc

  # GPG
  symremove "gpg/gpg.conf" "${prefix}/.gnupg" "gpg.conf"

  # Agents (pi and Claude Code)
  dotremove "agents" "$prefix" # .agents
  symremove "agents/agents" "${prefix}/.pi/agent" "agents" # .pi/agent/agents
  symremove "agents/AGENTS.md" "${prefix}/.pi/agent" "AGENTS.md"
  symremove "agents/AGENTS.md" "${prefix}/.claude" "CLAUDE.md"
  symremove "agents/skills" "${prefix}/.claude" "skills" # .claude/skills

)

install() (
  prefix="$1"
  print_status "Installing to $prefix..."

  # Commands
  mkdir -p "${prefix}/.local/bin"
  for link in ${BIN_LINKS}; do
    syminstall "${link%%:*}" "${prefix}/.local/bin" "${link#*:}"
  done

  # Bash
  dotinstall "bash/common.bash_profile" "$prefix" # .bash_profile
  dotinstall "bash/common.bashrc"       "$prefix" # .bashrc
  dotinstall "other/common.inputrc"     "$prefix" # .inputrc

  # Git
  if command_exists git; then
    dotinstall "git/common.gitconfig"   "$prefix" # .gitconfig
  else
    print_warning "Git is not installed; skipping .gitconfig setup."
  fi

  # Tmux
  if command_exists tmux; then
    dotinstall "tmux/common.tmux.conf"  "$prefix" # .tmux.conf
  else
    print_warning "Tmux is not installed; skipping .tmux.conf setup."
  fi

  # Vim
  if command_exists vim; then
    dotinstall "vim/common.vimrc"       "$prefix" # .vimrc
    dotinstall "vim/common.vim"         "$prefix" # .vim
  else
    print_warning "Vim is not installed; skipping .vimrc and .vim setup."
  fi

  # Neovim
  if command_exists nvim; then
    mkdir -p "${prefix}/.config/nvim"
    {
      printf 'set runtimepath^=%s/.vim runtimepath+=%s/.vim/after\n' \
        "$prefix" "$prefix"
      printf 'let &packpath = &runtimepath\n'
      printf 'source %s/.vimrc\n' "$prefix"
    } >"${prefix}/.config/nvim/init.vim"
    print_success "Create file ${prefix}/.config/nvim/init.vim"
  else
    print_warning "Neovim is not installed; skipping init.vim setup."
  fi

  # zsh
  if command_exists zsh; then
    dotinstall "zsh/common.zshrc"       "$prefix" # .zshrc
  else
    print_warning "Zsh is not installed; skipping .zshrc setup."
  fi

  # Mutt
  if command_exists mutt; then
    dotinstall "mutt/common.muttrc"     "$prefix" # .muttrc
  else
    print_warning "Mutt is not installed; skipping .muttrc setup."
  fi

  # GPG
  if command_exists gpg; then
    mkdir -p "${prefix}/.gnupg"
    chmod 700 "${prefix}/.gnupg"
    syminstall "gpg/gpg.conf" "${prefix}/.gnupg" "gpg.conf"
  else
    print_warning "GPG is not installed; skipping gpg.conf setup."
  fi

  # Agents (pi and Claude Code)
  # pi reads skills from ~/.agents/skills; Claude Code from ~/.claude/skills.
  # Claude Code also syncs claude.ai skills into agents/skills/synced
  # (gitignored) through this link.
  dotinstall "agents" "$prefix" # .agents
  mkdir -p "${prefix}/.pi/agent" "${prefix}/.claude"
  syminstall "agents/agents" "${prefix}/.pi/agent" "agents" # .pi/agent/agents
  syminstall "agents/AGENTS.md" "${prefix}/.pi/agent" "AGENTS.md"
  syminstall "agents/AGENTS.md" "${prefix}/.claude" "CLAUDE.md"
  syminstall "agents/skills" "${prefix}/.claude" "skills" # .claude/skills
)

main() {
  remove=0 prefix="" prefixes=0 options=1

  # Options may appear before or after the prefix.
  for arg in "$@"; do
    if [ "$options" -eq 1 ]; then
      case "$arg" in
        -h|--help) usage; exit 0 ;;
        -u|--uninstall) remove=1; continue ;;
        --) options=0; continue ;;
        -?*) usage_error "unrecognized option: ${arg}" ;;
      esac
    fi
    prefix="$arg"
    prefixes=$((prefixes + 1))
  done

  [ "$prefixes" -eq 1 ] || usage_error "expected exactly one <prefix>"
  [ -d "$prefix" ] || die "not a directory: ${prefix}"

  if [ "$remove" -eq 1 ]; then
    uninstall "$prefix"
  else
    install "$prefix"
  fi
}

main "$@"
