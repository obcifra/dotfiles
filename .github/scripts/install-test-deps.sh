#!/usr/bin/env bash
# Installs the programs test.sh exercises, using the system's package manager.
# Used by CI; also handy to prepare a container for a local run:
#   docker run --rm -v "$PWD:/src" -w /src rockylinux/rockylinux:9 \
#     sh -c 'bash .github/scripts/install-test-deps.sh && ./test.sh'
# (Rocky images ship bash; on Debian use: apt-get update && apt-get install -y bash first.)
set -euo pipefail

if command -v apt-get >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq --no-install-recommends \
    bash zsh tmux vim git gnupg procps openssh-client jq util-linux \
    findutils ca-certificates curl tar gzip >/dev/null
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y -q \
    bash zsh tmux vim-enhanced git-core gnupg2 procps-ng openssh-clients \
    jq util-linux findutils which tar gzip
  # The images ship curl-minimal, which conflicts with the curl package.
  command -v curl >/dev/null 2>&1 || dnf install -y -q curl-minimal
elif command -v brew >/dev/null 2>&1; then
  # macOS already has bash 3.2, zsh, vim and git; add what it lacks.
  brew install --quiet tmux jq gnupg
else
  echo "install-test-deps: no supported package manager found" >&2
  exit 1
fi
