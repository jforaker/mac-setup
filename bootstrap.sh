#!/usr/bin/env bash
# Idempotent macOS machine bootstrap.
# Safe to re-run: installs what is missing, backs up anything it replaces
# with a symlink, and leaves ~/.zshrc.local and ~/.gitconfig.local alone
# once they exist.

set -euo pipefail

readonly cyan='\033[36m'
readonly green='\033[32m'
readonly yellow='\033[33m'
readonly red='\033[31m'
readonly bold='\033[1m'
readonly reset='\033[0m'
readonly rule='──────────────────────────────────────────────────────────────'

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)" || exit 1
SUMMARY=()
SUDO_KEEPALIVE_PID=""

cleanup() {
  if [[ -n "${SUDO_KEEPALIVE_PID}" ]]; then
    kill "${SUDO_KEEPALIVE_PID}" 2>/dev/null || true
  fi
}
trap cleanup EXIT

info() { printf '%b==>%b %s\n' "$cyan" "$reset" "$*"; }
ok() { printf '%b ok%b %s\n' "$green" "$reset" "$*"; }
warn() { printf '%b !!%b %s\n' "$yellow" "$reset" "$*"; }
step() { printf '\n%b%s%b\n' "$bold" "$*" "$reset"; }

die() {
  printf '%berror%b %s\n' "$red" "$reset" "$*" >&2
  exit 1
}

record() {
  SUMMARY+=("$1")
}

require_macos() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    die "This bootstrap only supports macOS. It is the long-term machine setup for a new Mac."
  fi
}

ensure_sudo() {
  step "Administrator access"
  if sudo -n -v 2>/dev/null; then
    ok "sudo credentials already active"
  elif [[ -t 0 ]]; then
    info "Enter your macOS password once (needed for Homebrew and .pkg app installers)"
    if ! sudo -v; then
      die "Failed to obtain sudo access. Ensure this macOS user is an administrator, then re-run ./bootstrap.sh."
    fi
    ok "sudo credentials cached"
  else
    die "Administrator (sudo) access is required, and stdin is not a TTY to prompt for a password."
  fi

  # Keep the sudo timestamp warm until bootstrap.sh exits so long Brewfile
  # downloads (.pkg casks like Tailscale, Docker Desktop, Zulu JDK) don't expire mid-run.
  if [[ -z "${SUDO_KEEPALIVE_PID}" ]]; then
    (
      while kill -0 "$$" 2>/dev/null; do
        sudo -n -v 2>/dev/null || exit 0
        sleep 50
      done
    ) &
    SUDO_KEEPALIVE_PID=$!
  fi
}

install_xcode_clt() {
  step "Xcode Command Line Tools"
  if xcode-select -p >/dev/null 2>&1; then
    ok "Already installed ($(xcode-select -p))"
    record "Xcode CLT     already installed"
    return 0
  fi

  info "Requesting the Command Line Tools installer."
  info "If a macOS dialog opens, click Install and wait for it to finish."
  xcode-select --install || true

  local attempts=0
  local max_attempts=180
  until xcode-select -p >/dev/null 2>&1; do
    attempts=$((attempts + 1))
    if [[ "$attempts" -ge "$max_attempts" ]]; then
      die "Timed out waiting for Xcode Command Line Tools. Finish the install, then re-run ./bootstrap.sh."
    fi
    if [[ $((attempts % 6)) -eq 1 ]]; then
      warn "Still waiting for Command Line Tools (${attempts}/${max_attempts})..."
    fi
    sleep 5
  done

  ok "Installed ($(xcode-select -p))"
  record "Xcode CLT     installed"
}

load_brew_shellenv() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  elif command -v brew >/dev/null 2>&1; then
    eval "$(brew shellenv)"
  else
    die "Homebrew is not installed."
  fi
}

install_homebrew() {
  step "Homebrew"
  if command -v brew >/dev/null 2>&1 || [[ -x /opt/homebrew/bin/brew ]] || [[ -x /usr/local/bin/brew ]]; then
    ok "Already installed"
    record "Homebrew      already installed"
    return 0
  fi

  # NONINTERACTIVE=1 skips the "Press RETURN" prompt, but also makes Homebrew call
  # `sudo -n` (no password prompt), so sudo credentials must already be cached.
  if ! sudo -n -v 2>/dev/null; then
    sudo -v || die "sudo credentials are required to install Homebrew to /opt/homebrew."
  fi

  info "Installing Homebrew"
  local installer status
  installer="$(mktemp)"
  curl -fsSL "https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh" -o "$installer"
  set +e
  NONINTERACTIVE=1 /bin/bash "$installer"
  status=$?
  set -e
  rm -f "$installer"
  if [[ "$status" -ne 0 ]]; then
    die "Homebrew installer failed (exit ${status})."
  fi

  ok "Installed"
  record "Homebrew      installed"
}

trust_brewfile_taps() {
  local brewfile="$1"
  # Homebrew refuses formulae from third-party taps until they are trusted.
  # Trust only the taps the given Brewfile names.
  local tap taps=()
  while IFS= read -r tap; do
    taps+=("$tap")
  done < <(sed -nE 's/^tap "([^"]+)".*/\1/p' "$brewfile")
  if [[ "${#taps[@]}" -gt 0 ]] && brew trust --help >/dev/null 2>&1; then
    info "Trusting taps from $(basename "$brewfile"): ${taps[*]}"
    brew trust --tap "${taps[@]}"
  fi
}

install_brew_bundle() {
  step "Brewfile"
  if ! brew bundle --help >/dev/null 2>&1; then
    info "Installing Homebrew Bundle"
    brew tap homebrew/bundle
  fi

  trust_brewfile_taps "${REPO_DIR}/Brewfile"

  info "Applying ${REPO_DIR}/Brewfile"
  brew bundle --file="${REPO_DIR}/Brewfile"
  ok "Brew bundle finished"
  record "Brew bundle   applied"
}

use_fnm_env() {
  # fnm prints shell exports. Evaluating them puts the active Node on PATH.
  eval "$(fnm env --shell bash)"
}

setup_node() {
  step "Node, Corepack, and Yarn"
  if ! command -v fnm >/dev/null 2>&1; then
    info "Installing fnm"
    brew install fnm
  else
    ok "fnm already installed"
  fi

  use_fnm_env
  info "Installing the latest LTS Node"
  fnm install --lts
  # `fnm default` is the current subcommand. Older fnm used `fnm alias`.
  if ! fnm default lts-latest; then
    fnm alias default lts-latest
  fi
  fnm use lts-latest
  use_fnm_env

  if ! command -v node >/dev/null 2>&1; then
    die "fnm installed LTS Node but node is not on PATH."
  fi
  ok "Node $(node --version)"

  local version
  for version in "${NODE_VERSIONS_PINNED[@]}"; do
    if grep -qw "v${version}" < <(fnm list); then
      ok "Node v${version} already installed (pinned by a project)"
    else
      info "Installing Node v${version} (pinned by a project)"
      fnm install "$version"
    fi
  done

  if ! command -v corepack >/dev/null 2>&1; then
    info "corepack is not on PATH; installing it with npm"
    npm install -g corepack
  fi

  export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
  corepack enable
  info "Activating the current stable Yarn"
  corepack prepare yarn@stable --activate

  local yarn_version yarn_major version_dir
  version_dir="$(mktemp -d)"
  yarn_version="$(cd "$version_dir" && yarn --version)"
  rm -rf "$version_dir"
  yarn_major="${yarn_version%%.*}"
  # Older Corepack builds resolve "stable" to Yarn Classic. Upgrade and retry once.
  if [[ "$yarn_major" != "4" ]]; then
    info "Corepack resolved yarn@stable to ${yarn_version}; upgrading Corepack"
    npm install -g corepack
    corepack enable
    corepack prepare yarn@stable --activate
    version_dir="$(mktemp -d)"
    yarn_version="$(cd "$version_dir" && yarn --version)"
    rm -rf "$version_dir"
    yarn_major="${yarn_version%%.*}"
  fi
  if [[ "$yarn_major" != "4" ]]; then
    die "Expected Yarn 4.x from 'corepack prepare yarn@stable', got ${yarn_version}."
  fi
  if ! command -v yarn >/dev/null 2>&1; then
    die "Corepack did not put yarn on PATH."
  fi
  ok "Yarn ${yarn_version}"
  record "Node          $(node --version) via fnm (LTS, default)"
  record "Node pinned   ${NODE_VERSIONS_PINNED[*]} via fnm"
  record "Yarn          ${yarn_version} via Corepack"
}

# Node versions pinned by project .nvmrc files. LTS stays the default.
readonly NODE_VERSIONS_PINNED=(24.22.3)
# Global npm CLIs installed into the fnm LTS Node.
readonly NPM_GLOBALS=(vercel surge)

# Android SDK packages the React Native projects build against. Installed into
# the same root Android Studio uses, so both share one SDK.
readonly ANDROID_SDK_DIR="${HOME}/Library/Android/sdk"
readonly ANDROID_SDK_PACKAGES=(
  "platform-tools"
  "emulator"
  "cmdline-tools;latest"
  "platforms;android-36"
  "build-tools;36.0.0"
  "ndk;27.1.12297006"
  "cmake;3.22.1"
)

setup_android_sdk() {
  step "Android SDK"
  if ! command -v sdkmanager >/dev/null 2>&1; then
    warn "sdkmanager not found; skipping. It comes from the android-commandlinetools cask."
    record "Android SDK   skipped (no sdkmanager)"
    return 0
  fi
  local java_home
  if ! java_home="$(/usr/libexec/java_home -v 17 2>/dev/null)"; then
    warn "JDK 17 not found; skipping. It comes from the zulu@17 cask."
    record "Android SDK   skipped (no JDK 17)"
    return 0
  fi
  export JAVA_HOME="$java_home"

  local pkg missing=()
  for pkg in "${ANDROID_SDK_PACKAGES[@]}"; do
    # "platforms;android-36" lives at <sdk>/platforms/android-36.
    [[ -d "${ANDROID_SDK_DIR}/${pkg//;//}" ]] || missing+=("$pkg")
  done
  if [[ "${#missing[@]}" -eq 0 ]]; then
    ok "All SDK packages already installed in ${ANDROID_SDK_DIR}"
    record "Android SDK   already installed"
    return 0
  fi

  mkdir -p "$ANDROID_SDK_DIR"
  info "Accepting Android SDK licenses"
  { yes || true; } | sdkmanager --sdk_root="$ANDROID_SDK_DIR" --licenses >/dev/null
  info "Installing ${missing[*]}"
  sdkmanager --sdk_root="$ANDROID_SDK_DIR" "${missing[@]}"
  ok "Android SDK packages installed"
  record "Android SDK   installed ${missing[*]}"
}

configure_iterm2() {
  step "iTerm2"
  # iTerm2 reads com.googlecode.iterm2.plist from this folder at launch.
  defaults write com.googlecode.iterm2 PrefsCustomFolder -string "${REPO_DIR}/iterm2"
  defaults write com.googlecode.iterm2 LoadPrefsFromCustomFolder -bool true
  ok "iTerm2 loads prefs from ${REPO_DIR}/iterm2 (restart iTerm2 to apply)"
  record "iTerm2        prefs from ${REPO_DIR}/iterm2"
}

install_npm_globals() {
  step "Global npm CLIs"
  local pkg
  for pkg in "${NPM_GLOBALS[@]}"; do
    if npm ls -g --depth=0 "$pkg" >/dev/null 2>&1; then
      ok "${pkg} already installed"
    else
      info "Installing ${pkg}"
      npm install -g "$pkg"
    fi
  done
  record "npm globals   ${NPM_GLOBALS[*]}"
}

ensure_formula() {
  local formula="$1"
  local cmd="$2"

  if command -v "$cmd" >/dev/null 2>&1; then
    ok "${formula} already installed ($(command -v "$cmd"))"
    record "${formula}    already installed"
    return 0
  fi

  info "Installing ${formula}"
  brew install "$formula"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    die "Installed ${formula} but '${cmd}' is not on PATH."
  fi
  ok "${formula} installed"
  record "${formula}    installed"
}

ensure_cursor_cli() {
  step "Cursor CLI"
  local cursor_path
  if cursor_path="$(command -v cursor 2>/dev/null)" && [[ -x "$cursor_path" ]]; then
    ok "cursor CLI ready (${cursor_path})"
    record "cursor CLI    ready (${cursor_path})"
    return 0
  fi

  # grok-build-app installs "Grok Build.app" and normally links its bundled
  # `code` launcher to $HOMEBREW_PREFIX/bin/cursor; Cursor.app is checked as a
  # fallback for pre-existing standalone installs.
  local candidate app_bin=""
  for candidate in \
    "/Applications/Grok Build.app/Contents/Resources/app/bin/code" \
    "/Applications/Grok Build.app/Contents/Resources/app/bin/cursor" \
    "/Applications/Cursor.app/Contents/Resources/app/bin/cursor" \
    "/Applications/Cursor.app/Contents/Resources/app/bin/code"; do
    if [[ -x "$candidate" ]]; then
      app_bin="$candidate"
      break
    fi
  done

  if [[ -n "$app_bin" ]]; then
    local brew_prefix target_dir target_bin
    brew_prefix="$(brew --prefix)"
    target_dir="${brew_prefix}/bin"
    if [[ ! -w "$target_dir" ]]; then
      target_dir="${HOME}/.local/bin"
      mkdir -p "$target_dir"
    fi
    target_bin="${target_dir}/cursor"
    ln -sf "$app_bin" "$target_bin"
    ok "Linked ${target_bin} -> ${app_bin}"
    record "cursor CLI    linked (${target_bin})"
    return 0
  fi

  warn "'cursor' shell command is not on PATH yet."
  warn "Open Grok Build / Cursor and run 'Shell Command: Install '\''cursor'\'' command in PATH' from the Command Palette (Cmd+Shift+P)."
  record "cursor CLI    needs linking (run 'Install cursor command in PATH' in Grok Build / Cursor)"
}

write_local_if_missing() {
  local dest="$1"
  if [[ -e "$dest" || -L "$dest" ]]; then
    ok "Already exists: ${dest}"
    record "local file    unchanged  ${dest}"
    return 0
  fi

  local old_umask
  old_umask="$(umask)"
  umask 077
  cat >"$dest"
  umask "$old_umask"
  chmod 600 "$dest"
  ok "Created ${dest}"
  record "local file    created    ${dest}"
}

install_local_overrides() {
  step "Local overrides"
  write_local_if_missing "${HOME}/.zshrc.local" <<'EOF'
# Machine-specific shell settings and secrets.
# This file stays on this Mac. The mac-setup repo ignores *.local files.
# Put tokens, API keys, and host-only PATH tweaks here.
EOF

  write_local_if_missing "${HOME}/.gitconfig.local" <<'EOF'
# Machine-specific Git settings and secrets.
# This file stays on this Mac and is not part of the mac-setup repo.
# Put signing keys, tokens, and credential helpers here. Do not commit them.
#
# [user]
# 	signingkey = <your key id>
EOF
}

install_oh_my_zsh() {
  step "Oh My Zsh"
  if [[ -d "${HOME}/.oh-my-zsh" ]]; then
    ok "Already installed"
    record "Oh My Zsh     already installed"
    return 0
  fi

  info "Installing Oh My Zsh"
  local installer status
  installer="$(mktemp)"
  curl -fsSL "https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh" -o "$installer"
  # Keep our .zshrc (linked below), don't switch shells or start zsh mid-bootstrap.
  set +e
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes /bin/sh "$installer" --unattended
  status=$?
  set -e
  rm -f "$installer"
  if [[ "$status" -ne 0 ]]; then
    die "Oh My Zsh installer failed (exit ${status})."
  fi

  ok "Installed"
  record "Oh My Zsh     installed"
}

link_file() {
  local src="$1"
  local dest="$2"

  if [[ ! -e "$src" ]]; then
    die "Missing dotfile source: ${src}"
  fi

  mkdir -p "$(dirname "$dest")"

  if [[ -L "$dest" ]]; then
    local current
    current="$(readlink "$dest")"
    if [[ "$current" == "$src" ]]; then
      ok "Already linked: ${dest}"
      record "symlink       unchanged  ${dest}"
      return 0
    fi
  fi

  if [[ -e "$dest" || -L "$dest" ]]; then
    local backup
    backup="${dest}.bak.$(date +%Y%m%d%H%M%S)"
    while [[ -e "$backup" || -L "$backup" ]]; do
      backup="${backup}.1"
    done
    mv "$dest" "$backup"
    ok "Backed up ${dest} -> ${backup}"
    record "backup        ${dest} -> ${backup}"
  fi

  ln -s "$src" "$dest"
  ok "Linked ${dest} -> ${src}"
  record "symlink       ${dest} -> ${src}"
}

link_dotfiles() {
  step "Symlinks"
  link_file "${REPO_DIR}/zsh/.zshrc" "${HOME}/.zshrc"
  link_file "${REPO_DIR}/git/.gitconfig" "${HOME}/.gitconfig"

  # Grok Build (formerly Cursor) still reads user settings from Application Support/Cursor/User.
  local cursor_dir="${HOME}/Library/Application Support/Cursor/User"
  link_file "${REPO_DIR}/cursor/settings.json" "${cursor_dir}/settings.json"
  link_file "${REPO_DIR}/cursor/keybindings.json" "${cursor_dir}/keybindings.json"

  link_file "${REPO_DIR}/claude/CLAUDE.md" "${HOME}/.claude/CLAUDE.md"

  # Keep ~/.ssh private; ssh rejects keys and config others can write. Keys are copied by hand.
  mkdir -p "${HOME}/.ssh"
  chmod 700 "${HOME}/.ssh"
  link_file "${REPO_DIR}/ssh/config" "${HOME}/.ssh/config"
}

install_mobile_bundle() {
  local mobile_brewfile="${REPO_DIR}/Brewfile.mobile"
  trust_brewfile_taps "$mobile_brewfile"

  if command -v mas >/dev/null 2>&1 && ! mas account >/dev/null 2>&1; then
    warn "If App Store installs (Xcode, RocketSim) fail, sign in to the App Store and re-run with INSTALL_MOBILE=true ./bootstrap.sh."
  fi

  info "Applying ${mobile_brewfile}"
  brew bundle --file="${mobile_brewfile}"
  ok "Mobile brew bundle finished"
  record "Mobile bundle applied"

  ensure_formula watchman watchman
  ensure_formula cocoapods pod
  setup_android_sdk
}

maybe_install_mobile() {
  step "Mobile development (optional)"
  local choice="${INSTALL_MOBILE:-}"
  local install_mobile="false"

  if [[ -n "$choice" ]]; then
    case "$choice" in
      true)
        info "INSTALL_MOBILE=true; installing iOS and Android components."
        install_mobile="true"
        ;;
      false)
        info "INSTALL_MOBILE=false; skipping iOS and Android components."
        install_mobile="false"
        ;;
      *)
        die "Invalid INSTALL_MOBILE='${choice}'. Expected 'true' or 'false'."
        ;;
    esac
  elif [[ -t 0 ]]; then
    local answer=""
    printf 'Would you like to install components for iOS and Android development? This will take ~25 GB of additional storage on this machine. [y/N] '
    read -r answer || true
    case "$answer" in
      [yY] | [yY][eE][sS])
        install_mobile="true"
        ;;
      *)
        install_mobile="false"
        ;;
    esac
  else
    info "Non-interactive shell and INSTALL_MOBILE is unset; skipping mobile components."
  fi

  if [[ "$install_mobile" == "true" ]]; then
    install_mobile_bundle
  else
    ok "Skipped mobile toolchain (run INSTALL_MOBILE=true ./bootstrap.sh later to add it)"
    record "Mobile bundle skipped"
  fi
}

print_summary() {
  local line
  printf '\n%bmac-setup · bootstrap summary%b\n%s\n' "$bold" "$reset" "$rule"
  if [[ "${#SUMMARY[@]}" -gt 0 ]]; then
    for line in "${SUMMARY[@]}"; do
      printf '  %s\n' "$line"
    done
  fi
  printf '%s\n' "$rule"
  printf 'Re-run %b./bootstrap.sh%b any time. It only changes what is missing.\n' "$cyan" "$reset"
  printf 'Run %byarn helper%b for the short version of that checklist.\n\n' "$cyan" "$reset"
}

main() {
  require_macos
  printf '\n%bmac-setup · macOS bootstrap%b\n%s\n' "$bold" "$reset" "$rule"
  install_xcode_clt
  ensure_sudo
  install_homebrew
  load_brew_shellenv
  install_brew_bundle
  ensure_cursor_cli
  setup_node
  install_npm_globals
  configure_iterm2
  install_oh_my_zsh
  install_local_overrides
  link_dotfiles
  maybe_install_mobile
  print_summary
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
