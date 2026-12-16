#!/usr/bin/env bash

set -euo pipefail

readonly cyan='\033[36m'
readonly green='\033[32m'
readonly yellow='\033[33m'
readonly bold='\033[1m'
readonly reset='\033[0m'
readonly rule='──────────────────────────────────────────────────────────────'

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

command_line() {
  printf '  %b%-26s%b %s\n' "$cyan" "$1" "$reset" "$2"
}

environment_status() {
  local file="$1"

  if [[ -f "$file" ]]; then
    printf '%bready%b' "$green" "$reset"
  else
    printf '%bmissing%b' "$yellow" "$reset"
  fi
}

placeholder_status() {
  local file="$1"

  if [[ ! -f "$file" ]]; then
    printf '%bmissing%b' "$yellow" "$reset"
  elif grep -q 'PLACEHOLDER' "$file"; then
    printf '%breplace me%b' "$yellow" "$reset"
  else
    printf '%bcustomized%b' "$green" "$reset"
  fi
}

printf '\n%bmac-setup · local project helper%b\n%s\n' "$bold" "$reset" "$rule"

printf '\n%bBootstrap a new Mac%b\n' "$bold" "$reset"
command_line './bootstrap.sh' 'Install CLT, Homebrew, base Brewfile, Node, Yarn 4, and dotfile symlinks.'
command_line 'INSTALL_MOBILE=true ./bootstrap.sh' 'Include optional iOS/Android/React Native bundle (~25 GB).'
printf '  Safe to re-run. Files already in %s are backed up, then replaced with symlinks.\n' "\$HOME"
printf '  On a fresh Mac, clone this repository and run ./bootstrap.sh from the checkout.\n'

printf '\n%bRefresh the Brewfile%b\n' "$bold" "$reset"
command_line 'brew bundle dump --force' 'Overwrite Brewfile with the packages installed on this Mac.'
printf '  Prefer: brew bundle dump --force --file=./Brewfile\n'
printf '  Keep mobile-only packages in Brewfile.mobile, drop machine-only casks, then commit.\n'

printf '\n%bAdd a new dotfile%b\n' "$bold" "$reset"
printf '  1. Put the file in this repo (for example git/ or zsh/).\n'
printf '  2. Add a link_file call for it in bootstrap.sh.\n'
printf '  3. Re-run ./bootstrap.sh. It backs up whatever is already at the destination.\n'

printf '\n%bLocal and secret overrides%b\n' "$bold" "$reset"
printf '  These stay on the machine. *.local is gitignored. Never commit tokens.\n'
printf '  ~/.zshrc.local       %b\n' "$(environment_status "${HOME}/.zshrc.local")"
printf '  ~/.gitconfig.local   %b\n' "$(environment_status "${HOME}/.gitconfig.local")"
printf '  zsh/.zshrc sources ~/.zshrc.local when that file exists.\n'
printf '  git/.gitconfig includes ~/.gitconfig.local. Put signing keys and tokens there.\n'

printf '\n%bTracked templates%b\n' "$bold" "$reset"
printf '  Brewfile             %b\n' "$(placeholder_status 'Brewfile')"
printf '  Brewfile.mobile      %b\n' "$(placeholder_status 'Brewfile.mobile')"
printf '  zsh/.zshrc           %b\n' "$(placeholder_status 'zsh/.zshrc')"
printf '  git/.gitconfig       %b\n' "$(placeholder_status 'git/.gitconfig')"

printf '\n%s\nTip: run %byarn helper%b whenever you return to this project.\n\n' "$rule" "$cyan" "$reset"
