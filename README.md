# dotfiles

Developer setup for Jake Foraker's Macs. One `./bootstrap.sh` installs the dev toolchain (Homebrew packages, editors, Node, Ruby, Java, Android SDK) and links shell, Git, editor and terminal config. Personal apps (browsers, music, chat, notes) are installed by hand and are not part of this repo. It does not clone app repos.

## Set up a new Mac

```bash
git clone https://github.com/jforaker/dotfiles.git ~/dotfiles && cd ~/dotfiles && ./bootstrap.sh
```

`bootstrap.sh` is safe to re-run. It:

- installs Xcode Command Line Tools and Homebrew when they are missing, then applies the Brewfile (CLIs, dev casks, Xcode from the App Store, VS Code extensions)
- installs the current LTS Node with fnm as the default, plus Node versions projects pin in `.nvmrc`, and Yarn 4 through Corepack
- installs Ruby 3.3.7 (global) and 4.0.9 with rbenv
- installs the Android SDK packages the React Native apps build against (platform 36, build-tools 36.0.0, NDK 27.1.12297006, CMake 3.22.1) into `~/Library/Android/sdk`
- ensures Watchman and CocoaPods, installs the `vercel` and `surge` npm CLIs and Oh My Zsh
- points iTerm2 at `iterm2/` for its preferences
- symlinks `zsh/.zshrc`, `git/.gitconfig`, `cursor/*.json`, `claude/CLAUDE.md` and `ssh/config` into place

Existing files are moved aside with a timestamped `.bak` suffix before linking. `~/.zshrc.local` and `~/.gitconfig.local` are created only if they do not already exist.

Run `yarn helper` any time you come back to this repo.

## Checked-in config

The Brewfile and the linked files are the real config. Settings changes in Cursor or iTerm2 show up as diffs here to commit or discard. `zsh/.zshrc` sources `~/.zshrc.local` and `~/.android.zsh` when they exist. `git/.gitconfig` includes `~/.gitconfig.local`. Tokens, app passwords, signing keys, and machine-only paths belong in those local files, which are not in this repo.

To refresh the Brewfile later, run `brew bundle dump --force --file=./Brewfile`. Read the dump and keep only developer tooling.

## New Mac checklist

Before running `./bootstrap.sh`:

1. Sign in to the App Store, so the Brewfile can install Xcode and RocketSim with `mas`.
2. Copy these over from the old Mac yourself (they are not in this repo):
   - SSH keys from `~/.ssh/` (the config is in this repo), and any GPG signing key
   - `~/.zshrc.local`, `~/.gitconfig.local`, and `~/.android.zsh` (emulator helpers and keystore settings)
3. Then run the bootstrap one-liner above.

After it finishes:

- Open Xcode once to accept the license and install components (or run `sudo xcodebuild -runFirstLaunch`).
- Restart iTerm2 so it loads the prefs from `iterm2/`.
- Sign in: `gh auth login`, `npm login`, `vercel login`, Docker Desktop, Cursor, VS Code (Settings Sync, Copilot), Claude Code (`claude`), Codex (`codex`), Android Studio, and `gitlab-runner register` if you use the runner.
- Install personal apps by hand.
