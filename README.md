## Set up a new Mac

### (based af setup script)

Before running `./bootstrap.sh`:

1. If you plan to install mobile tooling (`Brewfile.mobile`), sign in to the App Store first so `mas` can install Xcode and RocketSim.
2. Copy these over from the old Mac yourself (they are not in this repo):
   - SSH keys from `~/.ssh/` (the config is in this repo), and any GPG signing key
   - `~/.zshrc.local`, `~/.gitconfig.local`, and (if doing mobile dev) `~/.android.zsh` (emulator helpers and keystore settings)
3. Clone this repository into a directory of your choice, then run `./bootstrap.sh` from the checkout.

It:

- installs Xcode Command Line Tools and Homebrew when they are missing, then applies `Brewfile` (base CLIs, AI/dev casks, Tailscale, VS Code extensions)
- verifies `cursor .` works with `grok-build-app` / Cursor (linking the bundled CLI onto `PATH` if needed)
- installs the current LTS Node with fnm as the default, plus Node versions projects pin in `.nvmrc`, and Yarn 4 through Corepack
- installs the `vercel` and `surge` npm CLIs and Oh My Zsh, links dotfiles, and points iTerm2 at `iterm2/` for its preferences
- prompts at the end whether to install optional iOS/Android/React Native tooling from `Brewfile.mobile` (~25 GB, plus Android SDK packages in `~/Library/Android/sdk`); set `INSTALL_MOBILE=true` or `INSTALL_MOBILE=false` to skip the prompt

After it finishes:

- Restart iTerm2 so it loads the prefs from `iterm2/`.
- If you installed the mobile bundle, open Xcode once to accept the license and install components (or run `sudo xcodebuild -runFirstLaunch`).

Run `yarn helper` any time you come back to this repo.
