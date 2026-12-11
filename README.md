## Set up a new Mac

### (based af setup script)

Clone this repository into a directory of your choice, then run `./bootstrap.sh` from the checkout.

It:

- installs Xcode Command Line Tools and Homebrew when they are missing, then applies the Brewfile (CLIs, dev casks, Xcode from the App Store, VS Code extensions)
- installs the current LTS Node with fnm as the default, plus Node versions projects pin in `.nvmrc`, and Yarn 4 through Corepack
- installs Ruby 3.3.7 (global) and 4.0.9 with rbenv
- installs the Android SDK packages the React Native apps build against (platform 36, build-tools 36.0.0, NDK 27.1.12297006, CMake 3.22.1) into `~/Library/Android/sdk`
- ensures Watchman and CocoaPods, installs the `vercel` and `surge` npm CLIs and Oh My Zsh
- points iTerm2 at `iterm2/` for its preferences

Run `yarn helper` any time you come back to this repo.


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
