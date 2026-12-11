# ── oh-my-zsh ────────────────────────────────────────────────
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
ZSH_DISABLE_COMPFIX=true
plugins=(git)
[ -f "$ZSH/oh-my-zsh.sh" ] && source "$ZSH/oh-my-zsh.sh"

# ── Homebrew / editor ────────────────────────────────────────
if [[ "$(uname -p)" == "arm" ]]; then
  export HOMEBREW_PREFIX=/opt/homebrew
  alias oldbrew=/usr/local/bin/brew
else
  export HOMEBREW_PREFIX=/usr/local
fi
export PATH="$HOMEBREW_PREFIX/bin:$PATH"
export EDITOR="$HOMEBREW_PREFIX/bin/nano"
alias nano="$HOMEBREW_PREFIX/bin/nano"

# ── aliases ──────────────────────────────────────────────────
# python and pip both resolve to Homebrew's python3 on PATH, so they always match.
alias python=python3
alias pip=pip3
alias sudo='sudo -H '
alias mr='git push -u origin HEAD'
alias gpo='git push -u origin HEAD'
alias gcd='git checkout develop'

# ── gdo: Git. Done. Often. ───────────────────────────────────
gdo() {
  local branch
  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null) || {
    echo "❗ Not a git repository."
    return 1
  }

  case "$1" in
    push)       git push origin "$branch" ;;
    pushf | fp) git push -f origin "$branch" ;;
    pull)       git pull origin "$branch" ;;
    rebase)     git fetch origin develop && git rebase origin/develop ;;
    ci)
      shift
      git add .
      git commit -m "$*"
      ;;
    ship)
      shift
      git add .
      git commit -m "$*"
      git push -u origin HEAD
      ;;
    nuke)
      shift
      if [ "$#" -eq 0 ]; then
        echo "❗ Usage: gdo nuke <branch1> [branch2] [...]"
        return 1
      fi
      for b in "$@"; do
        echo "🗑️  Deleting branch: $b"
        git branch -D "$b"
      done
      ;;
    new)
      if [ -z "$2" ]; then
        echo "❗ Usage: gdo new <branch>"
        return 1
      fi
      git checkout -b "$2"
      ;;
    merged | m)
      local target="${2:-develop}"
      if [ "$branch" = "$target" ]; then
        echo "❗ Already on $target. Nothing to clean up."
        return 1
      fi
      git checkout "$target" && git pull && git branch -D "$branch"
      ;;
    status | s) git status ;;
    branch | b) echo "$branch" ;;
    help | -h | --help | "")
      echo ""
      echo "🔥 + 🧠 = gdo: Git. Done. Often. 💻"
      echo ""
      echo "Usage: gdo <command>"
      echo ""
      echo "Commands:"
      echo "  push            → git push origin <current-branch>"
      echo "  pushf | fp      → git push -f origin <current-branch>"
      echo "  pull            → git pull origin <current-branch>"
      echo "  rebase          → git fetch origin develop && git rebase origin/develop"
      echo "  ci <msg>        → git add . && git commit -m '<msg>'"
      echo "  ship <msg>      → git add . && commit && push -u origin HEAD"
      echo "  new <branch>    → git checkout -b <branch> (create + switch to new branch)"
      echo "  nuke <branch>   → git branch -D <branch> (delete local branch)"
      echo "  merged | m [br] → checkout <br> (default: develop), pull, delete the branch you were on"
      echo "  status | s      → git status"
      echo "  branch | b      → print current branch name"
      echo "  help            → show this help message"
      echo ""
      ;;
    *)
      echo "Unknown command: $1"
      echo "Try: gdo help"
      ;;
  esac
}

# reload: re-source ~/.zshrc (named so it does not shadow the terminal `reset`).
reload() {
  unfunction gdo 2>/dev/null
  source ~/.zshrc
  echo "✅ zsh config reloaded"
  echo ""
  gdo help
}

# rmdd: delete Xcode DerivedData (named so it does not shadow /bin/dd).
rmdd() {
  rm -rf ~/Library/Developer/Xcode/DerivedData
  echo "Removed all derived data."
}

# ── bb: branches ahead/behind ────────────────────────────────
bb() {
  local RED='\033[0;31m' GREEN='\033[0;32m' BLUE='\033[0;33m' YELLOW='\033[0;33m' NO_COLOR='\033[0m'
  local w1=5 w2=6 w3=30 w4=20 w5=40
  local fmt="${GREEN}%-${w1}s ${RED}%-${w2}s ${BLUE}%-${w3}s ${YELLOW}%-${w4}s ${NO_COLOR}%-${w5}s\n"
  local main_branch sha branch time description ahead_behind ahead behind branchdata

  main_branch=$(git rev-parse --abbrev-ref HEAD)
  printf "$fmt" "Ahead" "Behind" "Branch" "Last Commit" " "
  printf "$fmt" "-----" "------" "------------------------------" "-------------------" " "

  local IFS=$'\n'
  for branchdata in $(git for-each-ref --sort=-authordate \
      --format="%(objectname:short)@%(refname:short)@%(committerdate:relative)" \
      refs/heads/ --no-merged); do
    sha=$(echo "$branchdata" | cut -d '@' -f1)
    branch=$(echo "$branchdata" | cut -d '@' -f2)
    time=$(echo "$branchdata" | cut -d '@' -f3)
    if [ "$branch" != "$main_branch" ]; then
      description=$(git config branch."$branch".description)
      ahead_behind=$(git rev-list --left-right --count "$main_branch"..."$sha")
      ahead=$(echo "$ahead_behind" | cut -f2)
      behind=$(echo "$ahead_behind" | cut -f1)
      printf "$fmt" "$ahead" "$behind" "$branch" "$time" "$description"
    fi
  done
}

# ── Android ──────────────────────────────────────────────────
# bootstrap.sh installs the SDK here (the same root Android Studio uses).
export ANDROID_HOME="$HOME/Library/Android/sdk"
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"
# Emulator helpers and keystore settings stay in a local file (not in the repo).
[ -f ~/.android.zsh ] && source ~/.android.zsh

# ── Go ───────────────────────────────────────────────────────
export GOPATH="$HOME/go"
export PATH="$PATH:$GOPATH/bin"

# ── Java / React Native ──────────────────────────────────────
export PATH="$HOMEBREW_PREFIX/opt/openjdk/bin:$PATH"
# Gradle / React Native Android builds need JAVA_HOME (zulu@17 from the Brewfile)
_jdk17="$(/usr/libexec/java_home -v 17 2>/dev/null)" && export JAVA_HOME="$_jdk17"
unset _jdk17
export REACT_EDITOR=cursor

# ── Node (fnm) ───────────────────────────────────────────────
# bootstrap.sh installs Node LTS, pinned project versions, and Corepack's Yarn
# through fnm. --use-on-cd switches Node from .nvmrc / .node-version.
command -v fnm >/dev/null 2>&1 && eval "$(fnm env --use-on-cd --shell zsh)"

# mysql-client is keg-only, so Homebrew does not link it onto PATH.
export PATH="$HOMEBREW_PREFIX/opt/mysql-client/bin:$PATH"

export PATH="$HOME/.local/bin:$PATH"
export PATH="$PATH:$HOME/.maestro/bin"

# ── Simulators ───────────────────────────────────────────────
# Copies files into the Files app on every booted iOS simulator and into
# Downloads on every running Android emulator. Usage: simfile <files...>
simfile() {
  for f in "$@"; do
    for udid in $(xcrun simctl list devices booted | grep -oE '[0-9A-F-]{36}'); do
      dir="$(xcrun simctl get_app_container "$udid" com.apple.DocumentsApp groups | awk '/FileProvider.LocalStorage/{print $2}')/File Provider Storage"
      mkdir -p "$dir" && cp "$f" "$dir/"
    done
    for serial in $(adb devices | awk '/^emulator-.*device$/{print $1}'); do
      adb -s "$serial" push "$f" /sdcard/Download/ >/dev/null
    done
  done
  # Android lists pushed files in Downloads only after a media rescan.
  for serial in $(adb devices | awk '/^emulator-.*device$/{print $1}'); do
    adb -s "$serial" shell content call --method scan_volume --uri content://media --arg external_primary >/dev/null
  done
}

# ── machine-specific / secrets (gitignored) ──────────────────
[ -f ~/.zshrc.local ] && source ~/.zshrc.local

# Must be last so rbenv shims take priority over Homebrew's ruby/bundle/gem
command -v rbenv >/dev/null 2>&1 && eval "$(rbenv init - zsh)"
