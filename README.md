# mac-setup

### (based af setup script)

Idempotent bootstrap for a fresh personal or work MacBook. Safe to re-run at any time—it only installs or links what is missing and backs up any existing dotfiles before replacing them with symlinks.

---

## 1. Quick Start (Fresh Mac)

Open **Terminal** on the new Mac and run:

```bash
# 1. Install Xcode Command Line Tools (gives you git; click "Install" on the macOS prompt)
xcode-select --install

# 2. Clone this repo wherever you keep code
mkdir -p ~/code && cd ~/code
git clone https://github.com/jforaker/mac-setup.git
cd mac-setup

# 3. Run the bootstrap
./bootstrap.sh
```

> **Note:** If you plan to say **Yes** to the optional iOS/Android prompt at the end (~25 GB), sign into the **Mac App Store** first so `mas` can install Xcode and RocketSim.

You can also skip the interactive mobile prompt by passing `INSTALL_MOBILE`:

```bash
INSTALL_MOBILE=false ./bootstrap.sh   # Base setup only (no prompt)
INSTALL_MOBILE=true ./bootstrap.sh    # Base + iOS/Android toolchain (~25 GB)
```

---

## 2. What `./bootstrap.sh` Does

1. **Core & Base Packages ([`Brewfile`](./Brewfile))**
   - Installs Xcode Command Line Tools and Homebrew (if missing).
   - Installs base CLIs (`fnm`, `fzf`, `gh`, `glab`, `go`, `httpie`, `jq`, `mas`, `mole`, `nano`, `python@3.11`, `ripgrep`, `cmake`, `espressif/eim/eim`).
   - Installs desktop & AI coding apps (`grok-build-app` / Cursor, `visual-studio-code`, `claude-code`, `codex`, `antigravity`, `antigravity-ide`, `antigravity-cli`, `t3-code`, `muse-code`, `iterm2`, `docker-desktop`, `postgres-app`, `postico`, `tailscale-app`).
   - Installs base VS Code extensions and verifies the `cursor` shell command is linked on `PATH`.
2. **Node & Web Tooling**
   - Installs the latest LTS Node via `fnm` (as default), pinned project Node versions, Yarn 4 via Corepack, and global CLIs (`vercel`, `surge`).
3. **Shell, Terminal & Dotfiles**
   - Installs Oh My Zsh and points iTerm2 at [`iterm2/`](./iterm2) for preferences.
   - Symlinks `~/.zshrc`, `~/.gitconfig`, `~/.ssh/config`, `~/.claude/CLAUDE.md`, and Cursor `settings.json` / `keybindings.json` (backing up any existing files to `*.bak.<timestamp>`).
   - Creates blank, gitignored `~/.zshrc.local` and `~/.gitconfig.local` (`chmod 600`) for machine-specific overrides and secrets.
4. **Optional Mobile Toolchain ([`Brewfile.mobile`](./Brewfile.mobile))**
   - Prompts at the end to optionally install Xcode, RocketSim, Android Studio, Android Command Line Tools, JDK 11 & 17 (`zulu`), CocoaPods, Fastlane, Gradle, Kotlin, Maestro, Watchman, `xcbeautify`, Reactotron, and Android SDK packages (`~/Library/Android/sdk`).

---

## 3. After Bootstrap Finishes

### Restart iTerm2
Quit and reopen **iTerm2** so it loads the preferences from `iterm2/` and starts a fresh `zsh` session.

### Generate an SSH Key & Sign In to GitHub / GitLab
Generate a fresh key for this machine (don't copy private keys between laptops):

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

Then authenticate your Git CLIs (this can also upload your SSH key automatically):

```bash
gh auth login
glab auth login   # if using GitLab on this machine
```

### Work / Machine-Specific Overrides (Important for a Business Mac)
The tracked [`.gitconfig`](./git/.gitconfig) defaults to your personal name/email, then includes `~/.gitconfig.local`. On a **work MacBook**, override your Git identity (and any signing keys) in `~/.gitconfig.local`:

```ini
# ~/.gitconfig.local
[user]
	name = Jake Foraker
	email = jake@yourcompany.com
```

Put any machine-only API keys, tokens, or `PATH` exports in `~/.zshrc.local`—both `*.local` files stay strictly on the machine (`chmod 600`) and are never committed.

### If You Installed the Mobile Bundle
Accept the Xcode license and finish its first-launch component install:

```bash
sudo xcodebuild -runFirstLaunch
```

---

## 4. Day-to-Day Maintenance

Run `yarn helper` from this repo any time for a quick cheat sheet of common commands and local file status.
