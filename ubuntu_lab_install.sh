#!/usr/bin/env bash
# Ubuntu Lab Machine Setup Script
# @Author: kk
# @Date:   2026-04-06
#
# Global install for lab machines — all tools installed system-wide to /usr/local
# so every user on the machine can access them without per-user setup.
# Run while logged in as the lab-admin (SUDOER_ACCOUNT) with sudo privileges.
#
# RESILIENT BY DESIGN:
#   * No `set -e`. One failing step never aborts the whole run.
#   * Every step is idempotent (safe to re-run; skips work already done).
#   * Each step's PASS/FAIL/SKIP is recorded and printed in a summary.
#   * A final verify_install() actually TESTS the installation. The script
#     exits non-zero if any CRITICAL check fails — "success" is earned, not
#     assumed.

# ============================================================
# Account Configuration  — EDIT THESE TWO BEFORE RUNNING
# ============================================================
# These two variables decide WHICH user accounts get the standard lab home
# environment (dot files from the ubuntu_home repo). They do NOT affect the
# system-wide tools, which always install to /usr/local for everyone.
#
#   SUDOER_ACCOUNT   The lab-admin account you are logged in as to run this
#                    script (it has sudo; default: csblab on gnome, cscmu on
#                    xfce). Its OWN dot files are overwritten
#                    with the standard lab set — but ONLY if the user actually
#                    running the script equals this name. If someone runs the
#                    script from a different (e.g. personal) account, that
#                    account's dot files are LEFT UNTOUCHED. This guard exists
#                    because the dot files come from a shared repo and would
#                    otherwise clobber a personal setup.
#
#   STUDENT_ACCOUNT  The restricted, NO-sudo account students log in to. It is
#                    created automatically if missing (password from
#                    student_password.txt, else the built-in default) and
#                    ALWAYS receives the standard lab dot files.
#
# Change these to match your site before running. Each can also be overridden
# at run time via an environment variable, e.g. for non-interactive automation:
#   DESKTOP=xfce STUDENT_ACCOUNT=csmajor SUDOER_ACCOUNT=cscmu bash ubuntu_lab_install.sh
#
#   DESKTOP          REQUIRED. Which kind of machine this is:
#                      xfce   csmajor room public computers (account csmajor)
#                      gnome  lab computers for class and exams (account student)
#                    There is no default and no autodetection on purpose: the xfce
#                    path deletes any account named `student`, which on a lab box is
#                    the real account, and XFCE boxes can also have gnome-shell.
#
# DESKTOP, SUDOER_ACCOUNT, STUDENT_ACCOUNT and STUDENT_PASSWORD can also live in a
# private .env next to this script. A value set in the environment wins.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Parsed, not sourced: a password containing < or $ would break the shell.
env_file_value() { grep -m1 "^$1=" "$SCRIPT_DIR/.env" 2>/dev/null | cut -d= -f2-; }
DESKTOP="${DESKTOP:-$(env_file_value DESKTOP)}"
SUDOER_ACCOUNT="${SUDOER_ACCOUNT:-$(env_file_value SUDOER_ACCOUNT)}"
STUDENT_ACCOUNT="${STUDENT_ACCOUNT:-$(env_file_value STUDENT_ACCOUNT)}"
STUDENT_PASSWORD="${STUDENT_PASSWORD:-$(env_file_value STUDENT_PASSWORD)}"
case "${DESKTOP:-}" in
  xfce)  DEFAULT_STUDENT_ACCOUNT="csmajor" DEFAULT_SUDOER_ACCOUNT="cscmu" ;;
  gnome) DEFAULT_STUDENT_ACCOUNT="student" DEFAULT_SUDOER_ACCOUNT="csblab" ;;
  *)
    echo "ERROR: set DESKTOP=xfce (csmajor room) or DESKTOP=gnome (lab, class and exam)." >&2
    echo "  e.g. DESKTOP=gnome SUDOER_ACCOUNT=<admin> bash ubuntu_lab_install.sh" >&2
    exit 2
    ;;
esac
SUDOER_ACCOUNT="${SUDOER_ACCOUNT:-$DEFAULT_SUDOER_ACCOUNT}"
STUDENT_ACCOUNT="${STUDENT_ACCOUNT:-$DEFAULT_STUDENT_ACCOUNT}"

# Password used when this script has to CREATE the student account.
# Public repo rule: never store the lab password here. Pass STUDENT_PASSWORD
# from the private deployment flow or provide a private student_password.txt.
STUDENT_PASSWORD="${STUDENT_PASSWORD:-}"

# Dot files / directories copied from the ubuntu_home repo into each managed
# home. This same list drives both the copy and the final verification, so
# "did every dot file land?" is checked against exactly what we install.
DOTFILE_ITEMS=(.bashrc .bash_profile .bash_aliases .dircolors .gitconfig \
               .byobu .config .emacs.d)

UBUNTU_HOME_REPO="https://github.com/kittipitch/ubuntu_home.git"
UBUNTU_HOME_TMP="/tmp/ubuntu_home"
# Haskell toolchain — PINNED to the versions in UBUNTU.md so lab machines
# mirror the autojudge. Do not bump these without updating UBUNTU.md too.
GHC_VER="9.6.7"
CABAL_VER="3.16.1.0"
STACK_VER="3.7.1"
HLS_VER="2.14.0.0"
HUNIT_VER="1.6.2.0"
QUICKCHECK_VER="2.14.3"
# QuickCheck/HUnit dependencies, frozen to the grader's exact set
SPLITMIX_VER="0.1.3.2"
RANDOM_VER="1.2.1.3"
CALLSTACK_VER="0.4.0"
ORMOLU_VER="0.7.2.0"
GHCITTY_VER="0.6.0"   # 204115 REPL (Rust; built once with a throw-away toolchain)
BUN_VER="1.3.14"
SWIPL_VER="10.0.2"   # = lab boxes + CMS graders; debs in the cs111env GitHub release
SWIPL_DEB="10.0.2-1-gb8d8f931a-nobleppa2"
GHC_ENV="/usr/local/lib/ghc-${GHC_VER}/lib/ghc.env"
GHC_PKGDB="/usr/local/lib/ghc-${GHC_VER}/lib/package.conf.d"
CABAL_PKGDB="/usr/local/lib/ghc-${GHC_VER}/cabal-store/ghc-${GHC_VER}/package.db"

PASSWORD_FILE="$SCRIPT_DIR/student_password.txt"

# Whether the installer (admin) account was provisioned with dot files this run
# (used by verify to know whether to check the admin home).
INSTALLER_PROVISIONED=0
INSTALLER_USER="${SUDO_USER:-$USER}"
INSTALLER_HOME="$(getent passwd "$INSTALLER_USER" | cut -d: -f6)"

# ------------------------------------------------------------
# Resilience helpers
# ------------------------------------------------------------
STEP_RESULTS=()   # "PASS|label" / "FAIL|label (rc=N)" / "SKIP|label"

# step "Label" cmd args...   — run a command/function, record result, NEVER abort.
step() {
  local label="$1"; shift
  echo ""
  echo "==> ${label}..."
  [[ -n "${LAB_DRY_RUN:-}" ]] && return 0  # list steps only (tests/test_lab_desktop_flag.sh)
  if "$@"; then
    STEP_RESULTS+=("PASS|${label}")
  else
    local rc=$?
    STEP_RESULTS+=("FAIL|${label} (rc=${rc})")
    echo "    [WARN] '${label}' failed (rc=${rc}); continuing."
  fi
}

# only_on <xfce|gnome> "Label" cmd...   — a step for one desktop; SKIP on the other.
only_on() {
  local want="$1"; shift
  if [[ "$DESKTOP" == "$want" ]]; then step "$@"
  else STEP_RESULTS+=("SKIP|$1 (${want} only)"); fi
}

# Download to a file with retries; return non-zero (and leave no partial file)
# if the result is empty. Prevents empty keys/tarballs from poisoning things.
fetch() {  # fetch <url> <dest>
  # --speed-time: a server that accepts and then says nothing would otherwise hang the run.
  curl -fsSL --retry 3 --retry-delay 2 --speed-time 60 --speed-limit 1024 -o "$2" "$1" || return 1
  [[ -s "$2" ]] || { rm -f "$2"; return 1; }
}

is_lab_cscmu_machine() {
  # "cscmu" marks the slow CS major room machines that must not run Docker.
  # Other account policy must continue to use SUDOER_ACCOUNT/STUDENT_ACCOUNT.
  # GNOME lab boxes have csblab as sudoer but need Docker (course 204212).
  [[ "$DESKTOP" == "xfce" ]] && id cscmu &>/dev/null
}

is_veriton_machine() {
  hostname | grep -qi 'veriton' && return 0
  hostnamectl 2>/dev/null | grep -qi 'veriton'
}

disable_unit_if_present() {  # disable_unit_if_present <unit>
  local unit="$1"
  if systemctl list-unit-files "$unit" --no-legend 2>/dev/null | grep -q "^${unit}[[:space:]]"; then
    sudo systemctl disable --now "$unit" 2>/dev/null || true
  else
    echo "    [skip] $unit not installed"
  fi
}

do_disable_veriton_slow_boot_services() {
  if ! is_veriton_machine; then
    echo "    [skip] not a Veriton host"
    return 0
  fi

  echo "    Disabling slow boot services on Veriton host..."
  local unit
  for unit in \
    NetworkManager-wait-online.service \
    apport.service \
    snapd.service \
    snapd.seeded.service \
    snapd.socket \
    snapd.apparmor.service \
    bluetooth.service \
    avahi-daemon.service \
    avahi-daemon.socket \
    cups.service \
    cups.socket \
    cups.path \
    cups-browsed.service \
    e2scrub_reap.service \
    e2scrub_all.service \
    e2scrub_all.timer \
    apt-daily.service \
    apt-daily.timer \
    apt-daily-upgrade.service \
    apt-daily-upgrade.timer
  do
    disable_unit_if_present "$unit"
  done
  return 0
}

# ============================================================
# Student account (create if missing)
# ============================================================
setup_student_account() {
  # Remove the image-default account before creating/fixing csmajor. On the
  # Veritons it owned UID 1001, which prevented a consistent csmajor UID.
  # XFCE only: on GNOME lab boxes `student` is the real account (reset_student.sh).
  if [[ "$DESKTOP" == "xfce" && "$STUDENT_ACCOUNT" != "student" ]] && id student &>/dev/null; then
    echo "    Removing legacy 'student' account..."
    sudo loginctl terminate-user student 2>/dev/null || true
    sudo pkill -KILL -u student 2>/dev/null || true
    sleep 2
    sudo userdel -f -r student 2>/dev/null || sudo userdel -f student 2>/dev/null || true
    sudo groupdel student 2>/dev/null || true
  fi

  if ! getent group "$STUDENT_ACCOUNT" &>/dev/null; then
    if getent group 1001 &>/dev/null; then
      sudo groupadd "$STUDENT_ACCOUNT" || true
    else
      sudo groupadd -g 1001 "$STUDENT_ACCOUNT" || true
    fi
  elif [[ "$(getent group "$STUDENT_ACCOUNT" | cut -d: -f3)" != "1001" ]] \
       && ! getent group 1001 &>/dev/null; then
    sudo groupmod -g 1001 "$STUDENT_ACCOUNT" || true
  fi

  # Prompt for a name only when missing AND we have a terminal; otherwise keep
  # the configured default (so the script is safe to run non-interactively).
  if ! id "$STUDENT_ACCOUNT" &>/dev/null && [ -t 0 ]; then
    read -rp "Account '$STUDENT_ACCOUNT' not found. Username to create [$STUDENT_ACCOUNT]: " input_user
    STUDENT_ACCOUNT="${input_user:-$STUDENT_ACCOUNT}"
  fi

  if ! id "$STUDENT_ACCOUNT" &>/dev/null; then
    echo "    Creating user '$STUDENT_ACCOUNT' (no sudo) with fixed UID 1001..."
    # IMPORTANT: Fixed UID 1001 ensures consistency across all lab boxes
    sudo useradd -m -s /bin/bash -u 1001 -g "$STUDENT_ACCOUNT" "$STUDENT_ACCOUNT" || return 1
    local pass="$STUDENT_PASSWORD"
    [[ -f "$PASSWORD_FILE" ]] && pass="$(cat "$PASSWORD_FILE")"
    if [[ -n "$pass" ]]; then
      echo "${STUDENT_ACCOUNT}:${pass}" | sudo chpasswd
      echo "    Password set for '$STUDENT_ACCOUNT'."
    else
      sudo passwd -l "$STUDENT_ACCOUNT" >/dev/null 2>&1 || true
      echo "    No student password provided; '$STUDENT_ACCOUNT' password login locked."
    fi
  else
    # Check if existing account has wrong UID and fix it
    local current_uid
    current_uid=$(id -u "$STUDENT_ACCOUNT" 2>/dev/null)
    if [[ "$current_uid" != "1001" ]]; then
      echo "    WARNING: '$STUDENT_ACCOUNT' has UID $current_uid (should be 1001)"
      echo "    Fixing UID to 1001 for consistency..."
      sudo usermod -u 1001 "$STUDENT_ACCOUNT"
      # Fix file ownership for the new UID
      sudo find /home -user "$current_uid" -exec chown -h "$STUDENT_ACCOUNT:$STUDENT_ACCOUNT" {} \; 2>/dev/null || true
      sudo find / -xdev -user "$current_uid" -exec chown -h "$STUDENT_ACCOUNT:$STUDENT_ACCOUNT" {} \; 2>/dev/null || true
      echo "    UID fixed to 1001"
    fi
    sudo usermod -g "$STUDENT_ACCOUNT" "$STUDENT_ACCOUNT" 2>/dev/null || true
    echo "    User '$STUDENT_ACCOUNT' already exists; leaving password unchanged."
  fi
  sudo usermod -G "" "$STUDENT_ACCOUNT" 2>/dev/null || true
  STUDENT_HOME="$(getent passwd "$STUDENT_ACCOUNT" | cut -d: -f6)"
  echo "    Student account: $STUDENT_ACCOUNT  (home: $STUDENT_HOME)"
  [[ -n "$STUDENT_HOME" ]]
}

do_student_policy() {
  echo "    Enforcing restricted student account policy..."
  id "$STUDENT_ACCOUNT" &>/dev/null || { echo "    [skip] '$STUDENT_ACCOUNT' missing"; return 1; }
  for grp in sudo admin wheel docker lxd; do
    if getent group "$grp" >/dev/null && id -nG "$STUDENT_ACCOUNT" | tr ' ' '\n' | grep -qx "$grp"; then
      sudo gpasswd -d "$STUDENT_ACCOUNT" "$grp" >/dev/null 2>&1 || true
      echo "      Removed '$STUDENT_ACCOUNT' from $grp."
    fi
  done
  return 0
}

# ============================================================
# System + basic tools
# ============================================================
do_no_mail() {
  dpkg -s postfix &>/dev/null || return 0
  echo "    Removing postfix (these machines send no mail)..."
  sudo apt purge -y postfix
}

do_system_update() {
  # apt update may exit non-zero because of unrelated broken third-party repos
  # already on the machine; that must not stop us. upgrade is best-effort.
  sudo apt update || echo "    (apt update reported errors — continuing)"
  sudo apt upgrade -y || echo "    (apt upgrade reported errors — continuing)"
  sudo timedatectl set-timezone Asia/Bangkok 2>/dev/null || true
  return 0
}

do_basic_tools() {
  sudo apt install -y \
    tar zip unzip git build-essential bash-completion xz-utils \
    python3-pip python3-venv pipenv pipx mypy \
    tmux byobu dos2unix xclip wl-clipboard fzf \
    vim neovim bat \
    wget curl gnupg ca-certificates \
    kdiff3
  # emacs-nox recommends a mail server, and postfix then listens on port 25.
  sudo apt install -y --no-install-recommends emacs-nox

  # Clipboard helper for the byobu copy bindings (~/.byobu/.tmux.conf). Picks
  # the backend at runtime: Wayland -> wl-copy, X11 -> xsel/xclip. xclip + the
  # wl-clipboard package above provide both so highlight-copy works either way.
  sudo tee /usr/local/bin/tmux-clip >/dev/null <<'TMUXCLIP'
#!/bin/sh
# tmux-clip — copy stdin to the system clipboard, auto-detecting Wayland vs X11.
if [ -n "$WAYLAND_DISPLAY" ] && command -v wl-copy >/dev/null 2>&1; then
    exec wl-copy
elif [ -n "$DISPLAY" ] && command -v xsel >/dev/null 2>&1; then
    exec xsel -i -b
elif [ -n "$DISPLAY" ] && command -v xclip >/dev/null 2>&1; then
    exec xclip -i -selection clipboard
else
    exec cat >/dev/null
fi
TMUXCLIP
  sudo chmod 755 /usr/local/bin/tmux-clip
}

# Programming fonts (UBUNTU.md §4): FiraCode + IosevkaTerm Nerd Font. The lab
# dot files set the terminal font to Iosevka, so the font must be present.
do_fonts() {
  sudo apt install -y fonts-firacode
  if ! fc-list 2>/dev/null | grep -qi "IosevkaTerm"; then
    local t; t="$(mktemp -d)"
    if fetch "https://github.com/ryanoasis/nerd-fonts/releases/download/v3.2.1/IosevkaTerm.zip" "$t/I.zip"; then
      unzip -qo "$t/I.zip" -d "$t/i" && sudo mkdir -p /usr/share/fonts/truetype/iosevka \
        && sudo cp "$t"/i/*.ttf /usr/share/fonts/truetype/iosevka/ && sudo fc-cache -f >/dev/null 2>&1
    else
      echo "    WARNING: IosevkaTerm download failed (FiraCode still installed)."
    fi
    rm -rf "$t"
  fi
}

# uv — fast Python package manager (UBUNTU.md §7). Installed GLOBALLY to
# /usr/local/bin; each managed account gets a ~/.venv (created in install_dotfiles).
do_uv() {
  command -v uv &>/dev/null && { echo "    uv already installed."; return 0; }
  curl -LsSf --retry 3 --speed-time 60 --speed-limit 1 https://astral.sh/uv/install.sh | sudo env UV_UNMANAGED_INSTALL="/usr/local/bin" sh
  command -v uv &>/dev/null || { echo "    [FAIL] uv did not install."; return 1; }
}

# lazydocker — terminal UI for Docker (UBUNTU.md §26), global binary.
do_lazydocker() {
  if is_lab_cscmu_machine; then
    echo "    [skip] cscmu lab machine: Docker tooling is intentionally not installed."
    return 0
  fi
  command -v lazydocker &>/dev/null && { echo "    lazydocker already installed."; return 0; }
  local ver t
  ver="$(curl -s https://api.github.com/repos/jesseduffield/lazydocker/releases/latest | grep -Po '"tag_name": "v\K[^"]*')"
  [ -n "$ver" ] || { echo "    WARNING: lazydocker version lookup failed."; return 1; }
  t="$(mktemp -d)"
  if fetch "https://github.com/jesseduffield/lazydocker/releases/latest/download/lazydocker_${ver}_Linux_x86_64.tar.gz" "$t/l.tgz"; then
    tar -C "$t" -xzf "$t/l.tgz" lazydocker && sudo install -m755 "$t/lazydocker" /usr/local/bin/
  else
    rm -rf "$t"; return 1
  fi
  rm -rf "$t"
}

# ============================================================
# Dot files (from ubuntu_home) — global toolchain stays shared
# ============================================================
clone_ubuntu_home() {
  sudo rm -rf "$UBUNTU_HOME_TMP"
  git clone --depth 1 -q "$UBUNTU_HOME_REPO" "$UBUNTU_HOME_TMP"
  [[ -d "$UBUNTU_HOME_TMP" ]]
}

install_dotfiles() {  # install_dotfiles <user> <home>
  local user="$1" home="$2"
  [[ -z "$user" || -z "$home" || ! -d "$home" ]] && { echo "    [skip] no home for '$user'"; return 1; }
  echo "    Installing dot files for '$user' ($home)..."

  # GOLDEN RULE: Preserve ntfy callback mechanism before wiping .config
  local ntfy_backup=""
  if [[ -d "$home/.config/major-room" ]]; then
    ntfy_backup=$(mktemp -d)
    echo "      [GOLDEN RULE] Backing up ntfy callback config..."
    sudo cp -a "$home/.config/major-room" "$ntfy_backup/"
    sudo cp -a "$home/bin/major-room-report.sh" "$ntfy_backup/" 2>/dev/null || true
  fi

  for item in "${DOTFILE_ITEMS[@]}"; do
    if [[ -e "$UBUNTU_HOME_TMP/$item" ]]; then
      # Remove existing target FIRST so a pre-existing symlink (e.g. a personal
      # dot file linked into Dropbox) is replaced, not written THROUGH.
      sudo rm -rf "$home/$item"
      sudo cp -rf "$UBUNTU_HOME_TMP/$item" "$home"/
    fi
  done

  # GOLDEN RULE: Restore ntfy callback mechanism after dotfiles install
  if [[ -n "$ntfy_backup" ]]; then
    echo "      [GOLDEN RULE] Restoring ntfy callback config..."
    sudo mkdir -p "$home/.config"
    sudo cp -a "$ntfy_backup/major-room" "$home/.config/"
    sudo mkdir -p "$home/bin"
    sudo cp -a "$ntfy_backup/major-room-report.sh" "$home/bin/" 2>/dev/null || true
    sudo chown -R "$user:$user" "$home/.config/major-room" "$home/bin/major-room-report.sh" 2>/dev/null || true
    sudo rm -rf "$ntfy_backup"
  fi
  # Lab ghcup env: points each home's ~/.ghcup/env at the GLOBAL toolchain
  # (/usr/local/.ghcup). The heavy toolchain is shared, never copied per user.
  if [[ -f "$UBUNTU_HOME_TMP/.ghcup/env-lab" ]]; then
    sudo mkdir -p "$home/.ghcup"
    sudo cp -f "$UBUNTU_HOME_TMP/.ghcup/env-lab" "$home/.ghcup/env"
  fi
  # Point per-user GHC default env → global env so plain `ghci` finds HUnit
  # without requiring explicit -package-env flags.
  local ghc_envdir="$home/.ghc/x86_64-linux-${GHC_VER}/environments"
  sudo mkdir -p "$ghc_envdir"
  sudo ln -sf "$GHC_ENV" "$ghc_envdir/default"
  # Ormolu/LSP verification file on the Desktop (see UBUNTU.md "Verify Ormolu
  # and LSP").
  sudo mkdir -p "$home/Desktop"
  sudo tee "$home/Desktop/TestSetup.hs" > /dev/null <<'HSEOF'
-- 1. Test LSP formatting (Ormolu):
--    Try to mess up indentation or remove spaces around '=',
--    then save the file. It should auto-format on save.
x = 1 + 2

-- Intentional type error to test LSP - uncomment
-- badValue :: Int
-- badValue = "this is not an int"

main :: IO ()
main = putStrLn "LSP is working!"
HSEOF
  # Base16 theme (UBUNTU.md §5): the dot files' .bashrc sources tinted-shell
  # when present. Clone it per account so the theme works.
  if [[ ! -d "$home/.config/tinted-shell" ]]; then
    sudo git clone -q --depth 1 https://github.com/tinted-theming/tinted-shell.git \
      "$home/.config/tinted-shell" 2>/dev/null || true
  fi
  # fzf shim: the dot files' .bashrc sources ~/.fzf.bash; point it at the
  # apt-installed fzf keybindings/completion so it works without junegunn's
  # per-user installer.
  printf 'source /usr/share/doc/fzf/examples/key-bindings.bash 2>/dev/null\nsource /usr/share/doc/fzf/examples/completion.bash 2>/dev/null\n' \
    | sudo tee "$home/.fzf.bash" >/dev/null
  # Per-account Python venv via uv (UBUNTU.md §7), if uv is installed.
  if command -v uv &>/dev/null && [[ ! -d "$home/.venv" ]]; then
    sudo -u "$user" /usr/local/bin/uv venv "$home/.venv" 2>/dev/null || true
  fi
  sudo chown -R "$user":"$user" "$home"
}

install_all_dotfiles() {
  clone_ubuntu_home || return 1
  # Student always provisioned.
  install_dotfiles "$STUDENT_ACCOUNT" "$STUDENT_HOME"
  # Installer (admin) provisioned ONLY if it is the designated SUDOER_ACCOUNT,
  # so a personal account running the script keeps its own dot files.
  if [[ "$INSTALLER_USER" == "$SUDOER_ACCOUNT" && "$INSTALLER_USER" != "$STUDENT_ACCOUNT" ]]; then
    local ihome; ihome="$(getent passwd "$INSTALLER_USER" | cut -d: -f6)"
    install_dotfiles "$INSTALLER_USER" "$ihome" && INSTALLER_PROVISIONED=1
  else
    echo "    Installer '$INSTALLER_USER' is not SUDOER_ACCOUNT ('$SUDOER_ACCOUNT'); leaving its dot files untouched."
  fi
  sudo rm -rf "$UBUNTU_HOME_TMP"
  return 0
}

# ============================================================
# ntfy Callback Mechanism (Discovery)
# ============================================================
# GOLDEN RULE: This function MUST preserve ~/.config/major-room/ntfy.conf
# and ~/bin/major-room-report.sh at ALL TIMES. The callback mechanism
# is critical for fleet discovery and must never be removed or broken.
# This step runs AFTER install_all_dotfiles which wipes ~/.config,
# so it MUST be called after that step in the main sequence.
do_ntfy_report() {
  # Check for required environment variables (credentials should be passed in)
  [[ -z "${NTFY_URL:-}" ]] && { echo "    [skip] NTFY_URL not set"; return 0; }
  [[ -z "${NTFY_TOPIC:-}" ]] && { echo "    [skip] NTFY_TOPIC not set"; return 0; }
  [[ -z "${NTFY_USER:-}" ]] && { echo "    [skip] NTFY_USER not set"; return 0; }
  [[ -z "${NTFY_PASS:-}" ]] && { echo "    [skip] NTFY_PASS not set"; return 0; }

  echo "    Installing ntfy callback mechanism (GOLDEN RULE - always preserved)..."
  # ntfy config for both csmajor and cscmu
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    local user; user="$(basename "$user_home")"
    echo "      Setting up ntfy for '$user' ($user_home)..."

    # Create ntfy config directory and config file using env vars
    # GOLDEN RULE: Always preserve this config - never remove during any installation
    sudo mkdir -p "$user_home/.config/major-room"
    sudo tee "$user_home/.config/major-room/ntfy.conf" > /dev/null <<NTFYEOF
NTFY_URL=$NTFY_URL
NTFY_TOPIC=$NTFY_TOPIC
NTFY_USER=$NTFY_USER
NTFY_PASS=$NTFY_PASS
NTFYEOF
    sudo chmod 600 "$user_home/.config/major-room/ntfy.conf"
    sudo chown -R "$user:$user" "$user_home/.config/major-room"

    # Deploy reporter script - GOLDEN RULE: Always preserve this script
    sudo mkdir -p "$user_home/bin"
    sudo tee "$user_home/bin/major-room-report.sh" > /dev/null <<'REPORTEOF'
#!/usr/bin/env bash
# Phone home at boot and every 15 minutes: publish this box's current network
# identity to the self-hosted ntfy server on score_cron (private topic, basic auth).
set -u
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/major-room/ntfy.conf"
[ -r "$CONF" ] || exit 0
. "$CONF"
[ -z "${NTFY_URL:-}" ] || [ -z "${NTFY_TOPIC:-}" ] && exit 0

for _ in $(seq 1 6); do
  if=$(ip route show default 2>/dev/null | awk '{print $5; exit}')
  [ -z "$if" ] && { sleep 15; continue; }
  mac=$(cat "/sys/class/net/$if/address" 2>/dev/null)
  [ -z "$mac" ] && { sleep 15; continue; }
  ip4=$(ip -4 -o addr show "$if" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1)
  [ -z "$ip4" ] && { sleep 15; continue; }
  hn=$(hostname)
  ts=$(date -u +%FT%TZ)
  msg="mac=$mac ip=$ip4 iface=$if host=$hn ts=$ts"
  code=$(curl -s -m 6 -o /dev/null -w '%{http_code}' \
    -u "${NTFY_USER:-}:${NTFY_PASS:-}" \
    -H "Title: $hn" -H "Tags: $mac" \
    -d "$msg" "${NTFY_URL%/}/${NTFY_TOPIC}" 2>/dev/null || echo 000)
  [ "$code" = "200" ] && exit 0
  sleep 15
done
exit 0
REPORTEOF
    sudo chmod +x "$user_home/bin/major-room-report.sh"
    sudo chown "$user:$user" "$user_home/bin/major-room-report.sh"

    # Create symlink for old crontab path compatibility
    sudo ln -sf "$user_home/bin/major-room-report.sh" "$user_home/major-room-report.sh" 2>/dev/null || true

    # Keep callback frequent. DHCP IPs change, so registry must refresh
    # even when a box did not reboot cleanly.
    local reboot_cron="@reboot $user_home/bin/major-room-report.sh"
    local interval_cron="*/15 * * * * $user_home/bin/major-room-report.sh"
    (
      sudo -u "$user" crontab -l 2>/dev/null | grep -v 'major-room-report.sh' || true
      echo "$reboot_cron"
      echo "$interval_cron"
    ) | sudo -u "$user" crontab -
    echo "        Installed @reboot + */15 callback crontab for '$user'"
  done

  # Test reporter once
  echo "      Testing reporter (csmajor)..."
  sudo -u "$STUDENT_ACCOUNT" "$STUDENT_HOME/bin/major-room-report.sh" && \
    echo "        ✓ Test report successful" || echo "        ⚠ Test report failed (may work on reboot)"
  return 0
}

# ============================================================
# Python
# ============================================================
do_python() {
  python3 --version
  sudo pip3 install --break-system-packages numpy pandas 2>/dev/null \
    || sudo pip3 install numpy pandas
}

# ============================================================
# Sublime Text
# ============================================================
do_sublime() {
  command -v subl &>/dev/null && { echo "    Sublime already installed."; return 0; }
  sudo apt install -y apt-transport-https
  # Fetch key to temp; install ONLY if non-empty so a failed download can never
  # write an empty key (which would break every later apt update).
  local t; t="$(mktemp)"
  curl -fsSL --retry 3 https://download.sublimetext.com/sublimehq-pub.gpg | gpg --dearmor > "$t" 2>/dev/null
  if [[ -s "$t" ]]; then
    sudo install -m644 "$t" /etc/apt/trusted.gpg.d/sublimehq-archive.gpg
    echo "deb https://download.sublimetext.com/ apt/stable/" | sudo tee /etc/apt/sources.list.d/sublime-text.list >/dev/null
    sudo apt update
    sudo apt install -y sublime-text
    rm -f "$t"
  else
    echo "    WARNING: could not download Sublime key; skipping Sublime."
    sudo rm -f /etc/apt/sources.list.d/sublime-text.list
    rm -f "$t"
    return 1
  fi
}

# ============================================================
# XFCE Desktop Environment (Apps, Theme, Panel)
# ============================================================
# GOLDEN RULE: All functions MUST preserve ~/.config/major-room/ntfy.conf
# and ~/bin/major-room-report.sh to maintain callback mechanism.

do_xfce_apps() {
  echo "    Installing desktop applications..."
  # Brave browser
  command -v brave-browser &>/dev/null && \
    echo "      Brave browser already installed." || {
    # Write the repo line only with a key in place: an unsigned repo fails every later
    # `apt update`, which silently cost a later step its packages (Node fell back to 18).
    local key; key="$(mktemp)"
    if fetch https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg "$key"; then
      sudo install -m644 "$key" /usr/share/keyrings/brave-browser-archive-keyring.gpg
      echo "deb [signed-by=/usr/share/keyrings/brave-browser-archive-keyring.gpg] https://brave-browser-apt-release.s3.brave.com/ stable main" | \
        sudo tee /etc/apt/sources.list.d/brave-browser-release.list >/dev/null
      sudo apt update
      sudo apt install -y brave-browser
    else
      echo "    WARNING: Brave key download failed; skipping Brave."
      sudo rm -f /etc/apt/sources.list.d/brave-browser-release.list
    fi
    rm -f "$key"
  }

  return 0
}

# Shared extra apps: pinta (image editor), eza (ls replacement), atril (PDF
# reader), OnlyOffice (office suite). OnlyOffice via its apt repo, NOT snap
# (snapd is disabled on the Veritons).
do_extra_apps() {
  echo "    Installing extra apps (atril, eza, Pinta(flatpak), OnlyOffice)..."
  sudo apt install -y atril
  # Pinta has no apt candidate on 24.04 -> install via Flatpak/Flathub (works on
  # Veritons too; snapd is disabled there). Remove any orphaned apt pinta.
  sudo apt install -y flatpak
  sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true
  sudo flatpak install -y --noninteractive flathub com.github.PintaProject.Pinta || \
    echo "    WARNING: Pinta flatpak install failed."
  dpkg -l pinta >/dev/null 2>&1 && sudo apt purge -y pinta 2>/dev/null || true
  # eza: try Ubuntu repo, else the eza-community apt repo.
  if ! sudo apt install -y eza 2>/dev/null; then
    sudo install -d -m 755 /etc/apt/keyrings
    # temp file + non-empty guard + install: an empty key would leave an unsigned
    # repo that breaks every apt update; gpg -o would prompt "overwrite?" on re-run
    local k; k="$(mktemp)"
    if curl -fsSL https://raw.githubusercontent.com/eza-community/eza/main/deb.asc | gpg --dearmor > "$k" 2>/dev/null \
        && [[ -s "$k" ]]; then
      sudo install -m 644 "$k" /etc/apt/keyrings/gierens.gpg
      echo "deb [signed-by=/etc/apt/keyrings/gierens.gpg] http://deb.gierens.de stable main" \
        | sudo tee /etc/apt/sources.list.d/gierens.list >/dev/null
      sudo apt update && sudo apt install -y eza
    else
      echo "    WARNING: eza key download failed; eza skipped."
    fi
    rm -f "$k"
  fi
  dpkg -l exa >/dev/null 2>&1 && sudo apt purge -y exa 2>/dev/null || true  # superseded by eza
  # OnlyOffice
  if ! command -v onlyoffice-desktopeditors &>/dev/null; then
    sudo install -d -m 755 /etc/apt/keyrings
    local k; k="$(mktemp)"
    if curl -fsSL https://download.onlyoffice.com/GPG-KEY-ONLYOFFICE | gpg --dearmor > "$k" 2>/dev/null \
        && [[ -s "$k" ]]; then
      sudo install -m 644 "$k" /etc/apt/keyrings/onlyoffice.gpg
      echo "deb [signed-by=/etc/apt/keyrings/onlyoffice.gpg] https://download.onlyoffice.com/repo/debian squeeze main" \
        | sudo tee /etc/apt/sources.list.d/onlyoffice.list >/dev/null
      sudo apt update && sudo apt install -y onlyoffice-desktopeditors
    else
      echo "    WARNING: OnlyOffice key download failed; OnlyOffice skipped."
    fi
    rm -f "$k"
  fi
  return 0
}

do_xfce_theme() {
  echo "    Installing XFCE desktop theme..."
  # Install Numix theme and icons
  sudo apt install -y numix-gtk-theme numix-icon-theme-circle

  # Apply theme for both csmajor and cscmu
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    local user; user="$(basename "$user_home")"
    echo "      Setting up theme for '$user'..."

    # Set Numix GTK and window manager theme via xfconf
    sudo -u "$user" xfconf-query -c xsettings -p /Net/ThemeName -s "Numix" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xsettings -p /Net/IconThemeName -s "Numix-Circle" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfwm4 -p /general/theme -s "Numix" -t string 2>/dev/null || true

    # Set SOLID dark grey background (#222222) - NO wallpaper image
    # This creates a solid color background instead of using an image
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/color-shading-type -s "solid" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/color1 -r -t uint8 34 -t uint8 34 -t uint8 34 -t uint8 255 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/color2 -r -t uint8 34 -t uint8 34 -t uint8 34 -t uint8 255 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/image-style -s 0 -t int 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/last-image -s "" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/image-path -s "" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor1/color-shading-type -s "solid" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor1/color1 -r -t uint8 34 -t uint8 34 -t uint8 34 -t uint8 255 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor1/color2 -r -t uint8 34 -t uint8 34 -t uint8 34 -t uint8 255 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor1/image-style -s 0 -t int 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor1/last-image -s "" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor1/image-path -s "" -t string 2>/dev/null || true

    # Set dark GTK theme preferences
    sudo -u "$user" xfconf-query -c xsettings -p /Gtk/ThemeName -s "Numix" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xsettings -p /Gtk/IconThemeName -s "Numix-Circle" -t string 2>/dev/null || true
    sudo -u "$user" xfconf-query -c xsettings -p /Gtk/FontName -s "Sans 10" -t string 2>/dev/null || true

    # Add xfce4-settings-autostart to ensure theme persists
    sudo mkdir -p "$user_home/.config/autostart"
    sudo tee "$user_home/.config/autostart/xfce4-settings-autostart.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=XFCE Settings Autostart
Exec=xfce4-settings-manager
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
    sudo chown "$user:$user" "$user_home/.config/autostart/xfce4-settings-autostart.desktop"
  done
  return 0
}

do_xfce_panel() {
  echo "    Setting up XFCE panel..."
  # Install xfce4-panel if not present
  sudo apt install -y xfce4-panel xfce4-whiskermenu-plugin

  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    local user; user="$(basename "$user_home")"
    echo "      Configuring panel for '$user'..."

    # Create panel config directory
    sudo mkdir -p "$user_home/.config/xfce4/panel"

    # Create launcher .desktop files
    local launcher_dir="$user_home/.local/share/applications"
    sudo mkdir -p "$launcher_dir"

    # Brave launcher
    sudo tee "$launcher_dir/brave-browser.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Version=1.0
Name=Brave Web Browser
GenericName=Web Browser
Comment=Browse the World Wide Web
Exec=brave-browser %U
Terminal=false
X-MultipleArgs=false
Type=Application
Icon=brave-browser
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;application/xml;
EOF

    # Sublime launcher
    sudo tee "$launcher_dir/sublime-text.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Version=1.0
Name=Sublime Text
GenericName=Text Editor
Comment=Sophisticated text editor
Exec=subl %F
Terminal=false
Type=Application
Icon=sublime-text
Categories=TextEditor;Development;
EOF

    sudo chown -R "$user:$user" "$launcher_dir"

    # Create panel configuration with launchers
    sudo tee "$user_home/.config/xfce4/panel/panels-1.rc" > /dev/null << 'PANELEOF'
panels=toc9hv1:1:57
toc9hv1:1:57=config
config=toc9hv1:1:57
toc9hv1:1:1=whiskermenu-button-1
toc9hv1:1:2=launcher-2
toc9hv1:1:3=launcher-3
toc9hv1:1:4=launcher-4
toc9hv1:1:5=tasklist-5
toc9hv1:1:6=systray-6
toc9hv1:1:7=clock-7

whiskermenu-button-1=plugin
plugin-2=plugin
plugin-3=plugin
plugin-4=plugin
plugin-5=plugin
plugin-6=plugin
plugin-7=plugin

plugin-2=launcher
plugin-3=launcher
plugin-4=launcher

clear=toc9hv1:1:57;3;4;5;6;7
PANELEOF

    # Create launcher plugin configs
    sudo mkdir -p "$user_home/.config/xfce4/panel/plugin-2"
    sudo tee "$user_home/.config/xfce4/panel/plugin-2/launcher-2.rc" > /dev/null << 'EOF'
[Entry]
Name=Brave Browser
Comment=Web Browser
Icon=brave-browser
Exec=brave-browser
EOF

    sudo mkdir -p "$user_home/.config/xfce4/panel/plugin-3"
    sudo tee "$user_home/.config/xfce4/panel/plugin-3/launcher-3.rc" > /dev/null << 'EOF'
[Entry]
Name=Sublime Text
Comment=Text Editor
Icon=sublime-text
Exec=subl
EOF

    sudo mkdir -p "$user_home/.config/xfce4/panel/plugin-4"
    sudo tee "$user_home/.config/xfce4/panel/plugin-4/launcher-4.rc" > /dev/null << 'EOF'
[Entry]
Name=Terminal
Comment=Terminal
Icon=terminal
Exec=xfce4-terminal
EOF

    sudo chown -R "$user:$user" "$user_home/.config/xfce4"
  done
  return 0
}

set_lightdm_autologin_file() {  # set_lightdm_autologin_file <path>
  local cfg="$1" tmp
  tmp="$(mktemp)"
  if [[ -f "$cfg" ]]; then
    sudo cp "$cfg" "$tmp"
    sudo chown "$(id -u):$(id -g)" "$tmp"
    if grep -q '^autologin-user=' "$tmp"; then
      sed -i "s/^autologin-user=.*/autologin-user=${STUDENT_ACCOUNT}/" "$tmp"
    else
      printf '\nautologin-user=%s\n' "$STUDENT_ACCOUNT" >> "$tmp"
    fi
  else
    printf '[Seat:*]\nautologin-user=%s\n' "$STUDENT_ACCOUNT" > "$tmp"
  fi
  sudo install -m 644 "$tmp" "$cfg"
  rm -f "$tmp"
}

do_enable_student_autologin() {
  echo "    Enabling LightDM autologin for '$STUDENT_ACCOUNT'..."
  id "$STUDENT_ACCOUNT" &>/dev/null || { echo "    [skip] '$STUDENT_ACCOUNT' missing"; return 1; }
  sudo mkdir -p /etc/lightdm/lightdm.conf.d
  # iMacs and Veritons read different LightDM layouts. Keep both explicit.
  set_lightdm_autologin_file /etc/lightdm/lightdm.conf
  set_lightdm_autologin_file /etc/lightdm/lightdm.conf.d/lightdm.conf
  return 0
}

# GNOME lab boxes: GDM autologin, same result as reset_student.sh but keeping any
# other settings in the file. Takes effect on the next GDM start; restarting it here
# would kill the session this script is running in.
do_gdm_autologin() {
  local cfg="${GDM_CUSTOM_CONF:-/etc/gdm3/custom.conf}"
  id "$STUDENT_ACCOUNT" &>/dev/null || { echo "    [skip] '$STUDENT_ACCOUNT' missing"; return 1; }
  echo "    Enabling GDM autologin for '$STUDENT_ACCOUNT'..."
  sudo mkdir -p "$(dirname "$cfg")"
  if [[ -f "$cfg" ]]; then
    [[ -f "${cfg}.lab.bak" ]] || sudo cp -a "$cfg" "${cfg}.lab.bak"
  else
    printf '[daemon]\n' | sudo tee "$cfg" >/dev/null
  fi
  grep -q '^\[daemon\]' "$cfg" || sudo sed -i '1i [daemon]' "$cfg"
  sudo sed -i -E '/^[[:space:]]*#?[[:space:]]*AutomaticLogin(Enable)?[[:space:]]*=/d' "$cfg"
  sudo sed -i "/^\[daemon\]/a AutomaticLoginEnable=true\nAutomaticLogin=${STUDENT_ACCOUNT}" "$cfg"
}

# Login policy. Major-room boxes (cscmu marker): NO autologin, and hide the
# sudoer from the greeter so students see/choose only the student account (the
# sudoer still works over SSH). Non-major-room: keep autologin to the student.
do_login_policy() {
  id "$STUDENT_ACCOUNT" &>/dev/null || { echo "    [skip] '$STUDENT_ACCOUNT' missing"; return 1; }
  sudo mkdir -p /etc/lightdm/lightdm.conf.d
  if is_lab_cscmu_machine; then
    echo "    Major-room login policy: NO autologin; hide '$SUDOER_ACCOUNT' from greeter."
    local f
    for f in /etc/lightdm/lightdm.conf /etc/lightdm/lightdm.conf.d/lightdm.conf; do
      [ -f "$f" ] && sudo sed -i '/^[[:space:]]*autologin-user=/d; /^[[:space:]]*autologin-user-timeout=/d' "$f"
    done
    printf '[Seat:*]\ngreeter-hide-users=false\ngreeter-show-manual-login=false\n' \
      | sudo tee /etc/lightdm/lightdm.conf.d/50-major-login.conf >/dev/null
    sudo install -d -m 755 /var/lib/AccountsService/users
    printf '[User]\nSystemAccount=true\n' | sudo tee "/var/lib/AccountsService/users/$SUDOER_ACCOUNT" >/dev/null
  else
    do_enable_student_autologin
  fi
  return 0
}

do_ip_screensaver() {
  # XScreenSaver (phosphor) showing hostname + CURRENT IP, but ONLY when the box
  # can actually reach the internet (so a stale DHCP IP is never displayed).
  # v6.08 reads ~/.xscreensaver (NOT ~/.config/xscreensaver/XScreenSaver).
  # Saver appears at 5 min; the monitor powers off (DPMS) at 35 min. Also
  # disables xfce4-screensaver (conflicts). Applied to both managed accounts.
  echo "    Configuring IP screensaver (phosphor) for managed users..."
  command -v xscreensaver &>/dev/null || \
    sudo apt install -y xscreensaver xscreensaver-data xscreensaver-data-extra xscreensaver-gl

  local user_home user
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    user="$(basename "$user_home")"
    echo "      Screensaver for '$user'..."

    sudo install -d -o "$user" -g "$user" -m 755 "$user_home/.local/bin"
    sudo tee "$user_home/.local/bin/major-room-saver-text.sh" >/dev/null <<'STXT'
#!/bin/bash
# Shown on the screensaver. Prints hostname + current IP only when the box can
# reach the internet (ping out); otherwise an offline notice (never a stale IP).
export LC_ALL=C
hn=$(hostname)
ifc=$(ip route show default 2>/dev/null | awk '{print $5; exit}')
ip4=$(ip -4 -o addr show "$ifc" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1)
if ping -c1 -W2 google.com >/dev/null 2>&1; then
  printf '%s\nIP: %s\nonline\n' "$hn" "${ip4:-unknown}"
else
  printf '%s\noffline\n' "$hn"
fi
STXT
    sudo chmod 755 "$user_home/.local/bin/major-room-saver-text.sh"
    sudo chown "$user:$user" "$user_home/.local/bin/major-room-saver-text.sh"

    sudo tee "$user_home/.xscreensaver" >/dev/null <<XSS
timeout:        0:05:00
cycle:          0:05:00
lockTimeout:    0:00:00
lock:           False
mode:           one
selected:       0
dpmsEnabled:    True
dpmsStandby:    0:35:00
dpmsSuspend:    0:35:00
dpmsOff:        0:35:00
textMode:       program
textProgram:    $user_home/.local/bin/major-room-saver-text.sh
programs:       phosphor -scale 4 -root
XSS
    sudo chown "$user:$user" "$user_home/.xscreensaver"

    sudo install -d -o "$user" -g "$user" -m 755 "$user_home/.config/autostart"
    sudo tee "$user_home/.config/autostart/xfce4-screensaver.desktop" >/dev/null <<'D'
[Desktop Entry]
Type=Application
Name=Screensaver
Exec=xfce4-screensaver
Hidden=true
X-GNOME-Autostart-enabled=false
D
    sudo tee "$user_home/.config/autostart/xscreensaver.desktop" >/dev/null <<'D'
[Desktop Entry]
Type=Application
Name=XScreenSaver
Exec=xscreensaver -nosplash
X-GNOME-Autostart-enabled=true
D
    sudo chown "$user:$user" \
      "$user_home/.config/autostart/xfce4-screensaver.desktop" \
      "$user_home/.config/autostart/xscreensaver.desktop"
  done
  return 0
}

# Apple keyboards (iMacs): make F1-F12 real function keys (fnmode=2) instead of
# media/brightness keys, so they reach byobu/tmux without holding Fn.
do_imac_fnkeys() {
  [[ -e /sys/module/hid_apple/parameters/fnmode ]] || { echo "    [skip] not an Apple keyboard"; return 0; }
  echo "    Setting Apple keyboard fnmode=2 (F-keys are function keys)..."
  echo "options hid_apple fnmode=2" | sudo tee /etc/modprobe.d/hid_apple.conf >/dev/null
  echo 2 | sudo tee /sys/module/hid_apple/parameters/fnmode >/dev/null 2>&1 || true
  sudo update-initramfs -u >/dev/null 2>&1 || true
  return 0
}

# Free F1/F11 in xfce4-terminal so byobu/tmux receive them (empty accel = pass-through).
do_terminal_accels() {
  echo "    Freeing xfce4-terminal F-keys for byobu/tmux..."
  local user_home user
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    user="$(basename "$user_home")"
    sudo install -d -o "$user" -g "$user" -m 700 "$user_home/.config/xfce4/terminal"
    sudo tee "$user_home/.config/xfce4/terminal/accels.scm" >/dev/null <<'D'
(gtk_accel_path "<Actions>/terminal-window/contents" "")
(gtk_accel_path "<Actions>/terminal-window/fullscreen" "")
D
    sudo chown "$user:$user" "$user_home/.config/xfce4/terminal/accels.scm"
  done
  return 0
}

# Thai keyboard layout: us,th, switch via Win+Space (matches Windows muscle
# memory) OR CapsLock tap (fallback for keyboards with no distinct Super key;
# Shift+Caps still gives true CapsLock). Both bind different physical keys so
# they coexist with no conflict.
do_keyboard_thai() {
  echo "    Adding Thai keyboard layout (us,th; Win+Space / CapsLock toggle)..."
  local user_home user
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    user="$(basename "$user_home")"
    sudo -u "$user" xfconf-query -c keyboard-layout -p /Default/XkbDisable -n -t bool -s false 2>/dev/null || true
    sudo -u "$user" xfconf-query -c keyboard-layout -p /Default/XkbLayout  -n -t string -s "us,th" 2>/dev/null \
      || sudo -u "$user" xfconf-query -c keyboard-layout -p /Default/XkbLayout -s "us,th" 2>/dev/null || true
    sudo -u "$user" xfconf-query -c keyboard-layout -p /Default/XkbVariant -n -t string -s "," 2>/dev/null || true
    sudo -u "$user" xfconf-query -c keyboard-layout -p /Default/XkbOptions/Group -n -t string -s "grp:win_space_toggle,grp:caps_toggle" 2>/dev/null \
      || sudo -u "$user" xfconf-query -c keyboard-layout -p /Default/XkbOptions/Group -s "grp:win_space_toggle,grp:caps_toggle" 2>/dev/null || true
  done
  set_system_keyboard
  return 0
}

# GNOME: same layouts, set in a LOCKED system dconf db. A lock is required: the
# reset_student.sh golden master carries a user-level sources=[('xkb','us')] that
# beats an unlocked system default (measured on the 24.04 VM, 2026-11-08). Only
# caps_toggle goes in xkb-options because GNOME already binds Super+Space itself.
do_keyboard_thai_gnome() {
  echo "    Adding Thai keyboard layout (us,th; locked system dconf)..."
  command -v dconf &>/dev/null || sudo apt install -y dconf-cli
  sudo install -d /etc/dconf/profile /etc/dconf/db/local.d/locks
  if [[ ! -f /etc/dconf/profile/user ]]; then
    printf 'user-db:user\nsystem-db:local\n' | sudo tee /etc/dconf/profile/user >/dev/null
  elif ! grep -qx 'system-db:local' /etc/dconf/profile/user; then
    echo 'system-db:local' | sudo tee -a /etc/dconf/profile/user >/dev/null
  fi
  sudo tee /etc/dconf/db/local.d/00-lab-thai >/dev/null <<'D'
[org/gnome/desktop/input-sources]
sources=[('xkb', 'us'), ('xkb', 'th')]
xkb-options=['grp:caps_toggle']
D
  sudo tee /etc/dconf/db/local.d/locks/lab-thai >/dev/null <<'D'
/org/gnome/desktop/input-sources/sources
/org/gnome/desktop/input-sources/xkb-options
D
  sudo dconf update || return 1
  set_system_keyboard
  return 0
}

set_system_keyboard() {
  if [[ -f /etc/default/keyboard ]]; then
    sudo sed -i 's/^XKBLAYOUT=.*/XKBLAYOUT="us,th"/' /etc/default/keyboard
    if grep -q '^XKBOPTIONS=' /etc/default/keyboard; then
      sudo sed -i 's/^XKBOPTIONS=.*/XKBOPTIONS="grp:win_space_toggle,grp:caps_toggle"/' /etc/default/keyboard
    else
      echo 'XKBOPTIONS="grp:win_space_toggle,grp:caps_toggle"' | sudo tee -a /etc/default/keyboard >/dev/null
    fi
  fi
  return 0
}

# Panel keyboard-layout indicator that follows the X group (so CapsLock layout
# switching updates it). The default "EN" comes from ibus (tracks its own engine,
# not the xkb group), so disable ibus and add the xfce4-xkb-plugin.
do_panel_language_indicator() {
  echo "    Panel keyboard-layout indicator (xfce4-xkb-plugin); disabling ibus..."
  sudo apt install -y xfce4-xkb-plugin >/dev/null 2>&1 || true
  local user_home user uid local_panel mx new i
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    user="$(basename "$user_home")"; uid="$(id -u "$user")"
    printf 'run_im none\n' | sudo tee "$user_home/.xinputrc" >/dev/null
    sudo chown "$user:$user" "$user_home/.xinputrc"
    local R=(sudo -u "$user" env DISPLAY=:0 XAUTHORITY="$user_home/.Xauthority" \
      XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" HOME="$user_home")
    "${R[@]}" bash -c 'pkill -u "$(id -u)" ibus-daemon 2>/dev/null; true'
    if "${R[@]}" xfconf-query -c xfce4-panel -p /plugins -lv 2>/dev/null | awk '{print $2}' | grep -qx xkb; then
      continue
    fi
    local_panel=$("${R[@]}" xfconf-query -c xfce4-panel -p /panels 2>/dev/null | sed -n 's/^[[:space:]]*\([0-9]\+\).*/\1/p' | head -1)
    local_panel=${local_panel:-1}
    mx=$("${R[@]}" xfconf-query -c xfce4-panel -p /plugins -lv 2>/dev/null | grep -oE 'plugin-[0-9]+' | grep -oE '[0-9]+' | sort -n | tail -1)
    new=$(( ${mx:-0} + 1 ))
    "${R[@]}" xfconf-query -c xfce4-panel -p "/plugins/plugin-$new" --create -t string -s xkb
    "${R[@]}" xfconf-query -c xfce4-panel -p "/plugins/plugin-$new/display-type" --create -t uint -s 1 2>/dev/null || true
    "${R[@]}" xfconf-query -c xfce4-panel -p "/plugins/plugin-$new/group-policy" --create -t uint -s 0 2>/dev/null || true
    local ids; mapfile -t ids < <("${R[@]}" xfconf-query -c xfce4-panel -p "/panels/panel-$local_panel/plugin-ids" 2>/dev/null \
                                    | sed -n 's/^[[:space:]]*\([0-9]\+\)[[:space:]]*$/\1/p')
    local args=(); for i in "${ids[@]}"; do args+=(-t int -s "$i"); done; args+=(-t int -s "$new")
    "${R[@]}" xfconf-query -c xfce4-panel -p "/panels/panel-$local_panel/plugin-ids" --create --force-array "${args[@]}"
    "${R[@]}" bash -c 'xfce4-panel -r >/dev/null 2>&1 &' || true
  done
  return 0
}

# ulauncher app launcher: autostart for managed users, Ctrl+Space to toggle.
do_ulauncher() {
  echo "    Installing ulauncher (Ctrl+Space launcher)..."
  if ! command -v ulauncher &>/dev/null; then
    local ver t
    ver="$(curl -s https://api.github.com/repos/Ulauncher/Ulauncher/releases/latest | grep -Po '"tag_name": "\K[^"]*')"
    if [[ -n "$ver" ]]; then
      t="$(mktemp --suffix=.deb)"
      if fetch "https://github.com/Ulauncher/Ulauncher/releases/download/${ver}/ulauncher_${ver}_all.deb" "$t"; then
        sudo apt install -y "$t" || { sudo dpkg -i "$t"; sudo apt-get -y -f install; }
      fi
      rm -f "$t"
    fi
  fi
  command -v ulauncher &>/dev/null || { echo "    WARNING: ulauncher install failed."; return 1; }
  local user_home user
  for user_home in "$STUDENT_HOME" "$INSTALLER_HOME"; do
    [[ ! -d "$user_home" ]] && continue
    user="$(basename "$user_home")"
    sudo install -d -o "$user" -g "$user" -m 755 "$user_home/.config/autostart"
    sudo tee "$user_home/.config/autostart/ulauncher.desktop" >/dev/null <<'D'
[Desktop Entry]
Type=Application
Name=Ulauncher
Comment=Application launcher
Exec=ulauncher --hide-window --no-window-shadow
Icon=ulauncher
Terminal=false
X-GNOME-Autostart-enabled=true
D
    sudo chown "$user:$user" "$user_home/.config/autostart/ulauncher.desktop"
    # Ctrl+Space toggles ulauncher (XFCE global shortcut).
    sudo -u "$user" xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Primary>space" -n -t string -s "ulauncher-toggle" 2>/dev/null \
      || sudo -u "$user" xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Primary>space" -s "ulauncher-toggle" 2>/dev/null || true
  done
  return 0
}

# GNOME lab and exam machines: nothing comes in except SSH. ssh is allowed before ufw
# turns on, so a run over SSH keeps its connection. Docker publishes ports through its own
# rules, around ufw, so containers can still expose ports during class.
do_firewall() {
  sudo ufw default deny incoming
  sudo ufw allow ssh
  sudo ufw --force enable
}

# Passes when only sshd listens beyond loopback. Run it before class starts containers.
verify_only_ssh_listens() {
  local open
  open="$(ss -Hltn | awk '{print $4}' | grep -vE '^(127\.|\[::1\])' | grep -vE ':22$')"
  [[ -z "$open" ]] || { echo "$open"; return 1; }
}

# Restrict SSH logins to the maintenance sudoer only (students never SSH in).
# sshd UNIONS all AllowUsers lines, so make the main config authoritative.
do_ssh_restrict() {
  # A missing account here would lock every admin out of SSH.
  id "$SUDOER_ACCOUNT" &>/dev/null || { echo "    [FAIL] SUDOER_ACCOUNT '$SUDOER_ACCOUNT' does not exist; SSH left unchanged."; return 1; }
  echo "    Restricting SSH to '$SUDOER_ACCOUNT' only..."
  local main=/etc/ssh/sshd_config
  sudo cp -a "$main" "${main}.major.bak" 2>/dev/null || true
  if sudo grep -qiE '^[[:space:]]*AllowUsers' "$main"; then
    sudo sed -ri "s/^[[:space:]]*AllowUsers.*/AllowUsers ${SUDOER_ACCOUNT}/I" "$main"
  else
    printf '\n# major-room: restrict SSH to the maintenance sudoer only\nAllowUsers %s\n' \
      "$SUDOER_ACCOUNT" | sudo tee -a "$main" >/dev/null
  fi
  sudo mkdir -p /etc/ssh/sshd_config.d
  printf '# major-room: restrict SSH to the maintenance sudoer only\nAllowUsers %s\n' \
    "$SUDOER_ACCOUNT" | sudo tee /etc/ssh/sshd_config.d/10-major-room.conf >/dev/null
  if sudo sshd -t 2>/dev/null; then
    sudo systemctl reload ssh 2>/dev/null || sudo systemctl reload sshd 2>/dev/null || true
  else
    echo "    WARNING: sshd config invalid; reverting."; sudo cp -a "${main}.major.bak" "$main"
    return 1
  fi
  return 0
}

# Let the student account control NetworkManager (wifi) from the panel applet,
# so a logged-in student physically at the console can add networks + type wifi
# passwords without an admin password popup. Wifi stays a SYSTEM connection
# (comes up at the greeter, keeps phoning home); this grants control only to a
# local+active session of the student account.
do_nm_polkit() {
  echo "    Granting '$STUDENT_ACCOUNT' NetworkManager control (polkit)..."
  sudo install -d -m 755 /etc/polkit-1/rules.d
  sudo tee /etc/polkit-1/rules.d/49-nm-csmajor.rules >/dev/null <<RULE
// Let the ${STUDENT_ACCOUNT} student account control NetworkManager (wifi) from
// the panel applet. Wifi stays a SYSTEM connection (comes up at the greeter,
// keeps phoning home); this only grants control to a ${STUDENT_ACCOUNT} session
// physically at the console.
polkit.addRule(function(action, subject) {
    if (action.id.indexOf("org.freedesktop.NetworkManager.") === 0 &&
        subject.user === "${STUDENT_ACCOUNT}" && subject.local && subject.active) {
        return polkit.Result.YES;
    }
});
RULE
  sudo chmod 644 /etc/polkit-1/rules.d/49-nm-csmajor.rules
  sudo systemctl restart polkit 2>/dev/null || true
  return 0
}

# GNOME lab (class/exam) boxes: built-in wifi is OFF, always. Exam boxes must
# have no path off the LAN, and a student must not be able to switch it back on.
# Built-in = a wlan device NOT on USB (onboard/PCIe cards have no "/usb" in their
# sysfs path); USB dongles are left alone so an admin can still plug one in on a
# setup day. NetworkManager is told to ignore the device (nothing in the panel,
# no polkit action can enable it) and its radio is soft-blocked at every boot.
do_wifi_off() {
  echo "    Turning built-in wifi off permanently (udev: NM unmanaged + rfkill)..."
  sudo tee /etc/udev/rules.d/70-lab-builtin-wifi-off.rules >/dev/null <<'RULE'
# cs111env lab install (gnome): built-in wifi off; USB wifi dongles untouched.
SUBSYSTEM=="net", ACTION=="add", ENV{DEVTYPE}=="wlan", DEVPATH!="*/usb*", ENV{NM_UNMANAGED}="1", RUN+="/bin/sh -c 'for f in /sys/class/net/%k/phy80211/rfkill*/soft; do echo 1 > $$f; done; /usr/sbin/ip link set %k down'"
RULE
  sudo chmod 644 /etc/udev/rules.d/70-lab-builtin-wifi-off.rules
  sudo udevadm control --reload
  sudo udevadm trigger --subsystem-match=net --action=add
  sudo udevadm settle 2>/dev/null || true
  return 0
}

# true when every built-in (non-USB) wifi device is soft-blocked and NM-unmanaged
builtin_wifi_off() {
  local d p
  for d in /sys/class/net/*; do
    [[ -d "$d/phy80211" ]] || continue
    p=$(readlink -f "$d")
    [[ "$p" == */usb* ]] && continue
    grep -qx 1 "$d"/phy80211/rfkill*/soft 2>/dev/null || return 1
    nmcli -t -f DEVICE,STATE dev status 2>/dev/null | grep -qx "$(basename "$d"):unmanaged" || return 1
  done
  return 0
}

# ============================================================
# Haskell — global install (shared by all users)
# ============================================================
do_haskell_deps() {
  sudo apt install -y build-essential curl libffi-dev libffi8 libgmp-dev \
    libgmp10 libncurses-dev pkg-config
}

do_ghc() {
  # Enforce the pinned version: if ghc is present but a DIFFERENT version,
  # fall through and reinstall the pinned one.
  ghc --version 2>/dev/null | grep -qF "$GHC_VER" && { echo "    ghc ${GHC_VER} present."; return 0; }
  mkdir -p ~/Downloads; cd ~/Downloads || return 1
  # Not `~/.ghc*`: that also matches ~/.ghcup, and the pinned dir holds the default env
  # link that the dot files step made earlier in this run.
  sudo find ~/.ghc -mindepth 1 -maxdepth 1 ! -name "x86_64-linux-${GHC_VER}" -exec rm -rf {} + 2>/dev/null
  sudo rm -rf ~/.cabal /usr/local/lib/ghc* 2>/dev/null
  sudo rm -f /usr/local/bin/ghc* 2>/dev/null
  local tb="ghc-${GHC_VER}-x86_64-ubuntu22_04-linux.tar.xz"
  fetch "https://downloads.haskell.org/~ghc/${GHC_VER}/${tb}" "$tb" || {
    echo "    WARNING: GHC download failed."; cd ~; return 1; }
  tar xf "$tb" || { cd ~; return 1; }
  cd "ghc-${GHC_VER}"*/ || { cd ~; return 1; }
  ./configure && sudo make install && sudo ln -sf /usr/local/bin/ghc /usr/bin/ghc
  local rc=$?; cd ~; return $rc
}

do_ghcup() {
  command -v ghcup &>/dev/null && { echo "    ghcup already installed."; return 0; }
  local t; t="$(mktemp)"
  fetch "https://downloads.haskell.org/~ghcup/0.1.50.2/x86_64-linux-ghcup-0.1.50.2" "$t" || {
    echo "    WARNING: ghcup download failed."; rm -f "$t"; return 1; }
  sudo install -m755 "$t" /usr/local/bin/ghcup
  rm -f "$t"
}

do_cabal() {
  cabal --version 2>/dev/null | grep -qF "$CABAL_VER" && { echo "    cabal ${CABAL_VER} present."; return 0; }
  export GHCUP_INSTALL_BASE_PREFIX=/usr/local
  # ghcup install+set enforces the pinned version even if another is installed.
  sudo -E ghcup install cabal "$CABAL_VER" && sudo -E ghcup set cabal "$CABAL_VER" \
    && sudo ln -sf /usr/local/.ghcup/bin/cabal /usr/local/bin/cabal
}

do_stack() {
  stack --version 2>/dev/null | grep -qF "$STACK_VER" && { echo "    stack ${STACK_VER} present."; return 0; }
  export GHCUP_INSTALL_BASE_PREFIX=/usr/local
  sudo -E ghcup install stack "$STACK_VER" && sudo -E ghcup set stack "$STACK_VER" \
    && sudo ln -sf /usr/local/.ghcup/bin/stack /usr/local/bin/stack
}

do_hunit() {
  # Enforce the pinned HUnit and QuickCheck versions in the global environment.
  # Check ghc.env (what GHC loads for students), not ghc-pkg: these packages live
  # in the cabal store db, not $GHC_PKGDB, and ghc-pkg list takes one name only.
  # Each is checked on its own: a re-run on a box that already has HUnit must
  # still install a missing QuickCheck.
  local need_hunit=1 need_qc=1
  grep -q "^package-id HUnit-${HUNIT_VER}-" "$GHC_ENV" 2>/dev/null \
    && { echo "    HUnit ${HUNIT_VER} present."; need_hunit=0; }
  grep -q "^package-id QuickCheck-${QUICKCHECK_VER}-" "$GHC_ENV" 2>/dev/null \
    && { echo "    QuickCheck ${QUICKCHECK_VER} present."; need_qc=0; }
  (( need_hunit || need_qc )) || return 0
  cabal update
  if (( need_hunit )); then
    sudo -E cabal --store-dir=/usr/local/lib/ghc-${GHC_VER}/cabal-store install \
      --lib "HUnit-${HUNIT_VER}" call-stack --constraint="call-stack ==${CALLSTACK_VER}" \
      --package-db="$GHC_PKGDB" --package-env="$GHC_ENV" \
      --global --overwrite-policy=always --force-reinstalls || return 1
  fi
  if (( need_qc )); then
    # QuickCheck: same version set as the grader (204115 property tests)
    sudo -E cabal --store-dir=/usr/local/lib/ghc-${GHC_VER}/cabal-store install \
      --lib "QuickCheck-${QUICKCHECK_VER}" \
      --constraint='containers installed' --constraint='bytestring installed' \
      --constraint='directory installed' --constraint='mtl installed' --constraint='stm installed' \
      --constraint="splitmix ==${SPLITMIX_VER}" --constraint="random ==${RANDOM_VER}" \
      --package-db="$GHC_PKGDB" --package-env="$GHC_ENV" \
      --global --overwrite-policy=always || return 1
  fi
}

do_ormolu() {
  # Enforce pinned ormolu — formatting output differs between versions, so the
  # judge version is mandatory. Replace any other version.
  ormolu --version 2>/dev/null | grep -qF "$ORMOLU_VER" && { echo "    ormolu ${ORMOLU_VER} present."; return 0; }
  export GHCUP_INSTALL_BASE_PREFIX=/usr/local
  sudo rm -f /usr/local/bin/ormolu
  sudo -E cabal install "ormolu-${ORMOLU_VER}" --install-method=copy --installdir=/usr/local/bin --overwrite-policy=always
}

do_hls() {
  haskell-language-server-wrapper --version 2>/dev/null | grep -qF "$HLS_VER" && { echo "    HLS ${HLS_VER} present."; return 0; }
  export GHCUP_INSTALL_BASE_PREFIX=/usr/local
  sudo -E ghcup install hls "$HLS_VER" && sudo -E ghcup set hls "$HLS_VER" || return 1
  local f
  for f in /usr/local/.ghcup/bin/haskell-language-server*; do
    sudo ln -sf "$f" /usr/local/bin/"$(basename "$f")"
  done
}

do_ghcitty() {
  # Required for 204115. Rust is only needed to BUILD it: use a throw-away toolchain in a temp
  # dir and install just the ~3 MB binary, so no 700 MB Rust stays on the lab box.
  ghcitty --version 2>/dev/null | grep -qF "$GHCITTY_VER" && { echo "    ghcitty ${GHCITTY_VER} present."; return 0; }
  local t rc; t="$(mktemp -d)" || return 1
  (
    set -e
    export RUSTUP_HOME="$t/rustup" CARGO_HOME="$t/cargo"
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --no-modify-path
    . "$CARGO_HOME/env"
    cargo install ghcitty --version "$GHCITTY_VER" --locked
    sudo install -m 755 "$CARGO_HOME/bin/ghcitty" /usr/local/bin/ghcitty
  ); rc=$?
  rm -rf "$t"
  return $rc
}

# ============================================================
# Other languages / tools
# ============================================================
do_java() {
  sudo apt install -y openjdk-21-jdk || return 1
  # another JDK already on the box stays the default unless pointed at 21
  local t
  for t in java javac; do
    sudo update-alternatives --set "$t" "/usr/lib/jvm/java-21-openjdk-amd64/bin/$t" >/dev/null || return 1
  done
}

do_node() {
  command -v node &>/dev/null && node -v | grep -q '^v24\.' && { echo "    node already current."; return 0; }
  curl -fsSL --retry 3 --speed-time 60 --speed-limit 1 https://deb.nodesource.com/setup_24.x | sudo -E bash -
  sudo apt install -y nodejs
  # The pipe hides a failed setup, and apt then installs Ubuntu's older Node.
  node -v 2>/dev/null | grep -q '^v24\.' || { echo "    [FAIL] node is $(node -v 2>/dev/null), wanted v24."; return 1; }
}

do_bun() {
  command -v bun &>/dev/null && [[ "$(bun --version)" == "$BUN_VER" ]] && { echo "    bun already current."; return 0; }
  mkdir -p ~/Downloads; cd ~/Downloads || return 1
  fetch "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VER}/bun-linux-x64.zip" bun.zip || {
    echo "    WARNING: Bun download failed."; cd ~; return 1; }
  unzip -qo bun.zip && sudo install -m 0755 bun-linux-x64/bun /usr/local/bin/bun
  local rc=$?
  cd ~
  return $rc
}

do_go() {
  # version, not just presence: an apt golang or another Go must not pass
  /usr/local/go/bin/go version 2>/dev/null | grep -qF go1.19.13 && { echo "    go already current."; return 0; }
  mkdir -p ~/Downloads; cd ~/Downloads || return 1
  fetch "https://go.dev/dl/go1.19.13.linux-amd64.tar.gz" go.tgz || {
    echo "    WARNING: Go download failed."; cd ~; return 1; }
  sudo rm -rf /usr/local/go
  sudo tar -C /usr/local -xzf go.tgz
  echo 'export PATH=$PATH:/usr/local/go/bin' | sudo tee /etc/profile.d/go.sh >/dev/null
  export PATH="$PATH:/usr/local/go/bin"
  cd ~
}

# One daemon only: docker-ce from Docker's repo, driven by the CLI and lazydocker.
# Docker Desktop, snap docker and docker.io would each bring a second daemon.
# docker.io and podman-docker are removed, not purged, so /var/lib/docker survives.
# Docker Desktop's images live in its own VM and are lost with it.
remove_other_dockers() {
  local p
  for p in docker-desktop docker.io podman-docker; do
    if dpkg -s "$p" &>/dev/null; then
      echo "    Removing $p (one Docker daemon only)..."
      sudo apt remove -y "$p"
    fi
  done
  if snap list docker &>/dev/null; then
    echo "    Removing snap docker (one Docker daemon only)..."
    sudo snap remove --purge docker
  fi
  hash -r
}

# GNOME lab: let the no-sudo student use Docker and lazydocker in class (course 204212).
# The docker group is root-equivalent, so reset_student.sh removes it for exams. After
# an exam, give it back with: sudo usermod -aG docker student
# Runs after do_docker, which creates the group. Takes effect at the next login.
do_student_docker_access() {
  getent group docker >/dev/null || { echo "    [FAIL] group docker missing"; return 1; }
  sudo usermod -aG docker "$STUDENT_ACCOUNT"
}

# Passes only with docker-ce as the single running daemon (rootless would add one).
verify_one_docker_daemon() {
  local p
  dpkg -s docker-ce &>/dev/null || return 1
  for p in docker-desktop docker.io podman-docker; do
    dpkg -s "$p" &>/dev/null && return 1
  done
  snap list docker &>/dev/null && return 1
  [[ "$(pgrep -xc dockerd)" == "1" ]]
}

do_docker() {
  if is_lab_cscmu_machine; then
    echo "    [skip] cscmu lab machine: Docker is intentionally not installed."
    return 0
  fi
  remove_other_dockers
  if command -v docker &>/dev/null; then
    echo "    docker already installed; ensuring service."
    sudo systemctl enable --now docker 2>/dev/null || true
    return 0
  fi
  sudo install -m0755 -d /etc/apt/keyrings
  # Temp-file + non-empty guard; install -m644 also avoids gpg's interactive
  # "overwrite?" prompt that bombs out under a non-interactive run.
  local t; t="$(mktemp)"
  curl -fsSL --retry 3 https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor > "$t" 2>/dev/null
  [[ -s "$t" ]] || { echo "    WARNING: docker key download failed."; rm -f "$t"; return 1; }
  sudo install -m644 "$t" /etc/apt/keyrings/docker.gpg; rm -f "$t"
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt update
  sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo systemctl enable --now docker
}

do_gh() {
  command -v gh &>/dev/null && { echo "    gh already installed."; return 0; }
  sudo mkdir -p -m 755 /etc/apt/keyrings
  local t; t="$(mktemp)"
  curl -fsSL --retry 3 https://cli.github.com/packages/githubcli-archive-keyring.gpg > "$t"
  [[ -s "$t" ]] || { echo "    WARNING: gh key download failed."; rm -f "$t"; return 1; }
  sudo install -m644 "$t" /etc/apt/keyrings/githubcli-archive-keyring.gpg
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg; rm -f "$t"
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  sudo apt update && sudo apt install -y gh
}

do_ruby()   { command -v ruby  &>/dev/null && return 0; sudo apt install -y ruby; }
do_prolog() {
  # Frozen at the grader/lab version from the cs111env GitHub release: the
  # swi-prolog PPA keeps moving and deletes superseded builds.
  swipl --version 2>/dev/null | grep -q "version ${SWIPL_VER} " && return 0
  local rel="https://github.com/kittipitch/cs111env/releases/download/swi-prolog-${SWIPL_VER}"
  local d f; d="$(mktemp -d)"
  for f in "swi-prolog-nox_${SWIPL_DEB}_amd64.deb" "swi-prolog_${SWIPL_DEB}_amd64.deb" SHA256SUMS; do
    fetch "$rel/$f" "$d/$f" || { echo "    WARNING: $f download failed."; rm -rf "$d"; return 1; }
  done
  (cd "$d" && sha256sum -c --quiet SHA256SUMS) || { echo "    WARNING: Prolog checksum mismatch."; rm -rf "$d"; return 1; }
  chmod 755 "$d" && chmod 644 "$d"/*   # apt reads local debs as the _apt user
  sudo apt-mark unhold swi-prolog swi-prolog-nox >/dev/null 2>&1
  local rm_x=""; dpkg -s swi-prolog-x &>/dev/null && rm_x="swi-prolog-x-"
  (cd "$d" && sudo apt-get install -y --allow-downgrades \
     "./swi-prolog-nox_${SWIPL_DEB}_amd64.deb" "./swi-prolog_${SWIPL_DEB}_amd64.deb" $rm_x) \
    || { rm -rf "$d"; return 1; }
  sudo apt-mark hold swi-prolog swi-prolog-nox >/dev/null
  rm -rf "$d"
}
do_racket() {
  command -v racket &>/dev/null && return 0
  # already unpacked, only the links missing: relink (the installer would abort)
  [[ -x /usr/racket/bin/racket ]] && { sudo ln -sf /usr/racket/bin/* /usr/local/bin/; return; }
  [[ -e /usr/racket ]] && sudo mv /usr/racket "/usr/racket.bak_$(date +%s)"
  mkdir -p ~/Downloads; cd ~/Downloads || return 1
  local inst="racket-minimal-8.12-x86_64-linux-bc.sh"
  fetch "https://download.racket-lang.org/releases/8.12/installers/${inst}" "$inst" || {
    echo "    WARNING: Racket download failed."; cd ~; return 1; }
  # --in-place --dest: no questions (plain `bash $inst` asked Unix-style vs in-place)
  sudo sh "./$inst" --in-place --dest /usr/racket </dev/null && sudo ln -sf /usr/racket/bin/* /usr/local/bin/
  local rc=$?; cd ~; return $rc
}

# ============================================================
# Verification — actually TEST the install; gate the exit code
# ============================================================
VFAIL=0   # critical verification failures
VWARN=0   # optional verification failures

vcrit() {  # vcrit "label" cmd...
  local label="$1"; shift
  if "$@" &>/dev/null; then echo "  [ OK ] $label"; else echo "  [FAIL] $label"; VFAIL=$((VFAIL+1)); fi
}
vopt() {   # vopt "label" cmd...
  local label="$1"; shift
  if "$@" &>/dev/null; then echo "  [ OK ] $label"; else echo "  [warn] $label (optional)"; VWARN=$((VWARN+1)); fi
}
vver() {   # vver "label" "expected-substring" cmd...   — CRITICAL exact-version check
  local label="$1" want="$2"; shift 2
  local out; out="$("$@" 2>&1)"
  if echo "$out" | grep -qF "$want"; then
    echo "  [ OK ] $label = $want"
  else
    echo "  [FAIL] $label expected '$want', got: $(echo "$out" | head -1)"
    VFAIL=$((VFAIL+1))
  fi
}

verify_hls_typecheck() {
  local f; f="$(mktemp --suffix=.hs)"
  printf 'main :: IO ()\nmain = putStrLn "ok"\n' > "$f"
  haskell-language-server-wrapper typecheck "$f" &>/dev/null
  local rc=$?; rm -f "$f"; return $rc
}

verify_account() {  # verify_account <user>
  local acct="$1"
  id "$acct" &>/dev/null || { echo "  [skip] account '$acct' absent"; return; }
  local home; home="$(getent passwd "$acct" | cut -d: -f6)"
  echo "  -- $acct ($home) --"
  local item
  for item in "${DOTFILE_ITEMS[@]}"; do
    if sudo test -e "$home/$item"; then echo "    [ OK ] $item"
    else echo "    [FAIL] $item MISSING"; VFAIL=$((VFAIL+1)); fi
  done
  if sudo grep -q "/usr/local/.ghcup/bin" "$home/.ghcup/env" 2>/dev/null; then
    echo "    [ OK ] .ghcup/env -> global toolchain"
  else echo "    [FAIL] .ghcup/env missing/!global"; VFAIL=$((VFAIL+1)); fi
  local ghc_env_link="$home/.ghc/x86_64-linux-${GHC_VER}/environments/default"
  if sudo test -L "$ghc_env_link" && sudo test -e "$ghc_env_link"; then
    echo "    [ OK ] GHC default env -> global (HUnit visible to plain ghci)"
  else echo "    [FAIL] GHC default env symlink missing"; VFAIL=$((VFAIL+1)); fi
  if sudo test -f "$home/.config/sublime-text/Packages/User/LSP.sublime-settings"; then
    echo "    [ OK ] Sublime LSP settings (correct path)"
  else echo "    [FAIL] Sublime LSP.sublime-settings missing/!correct path"; VFAIL=$((VFAIL+1)); fi
  if sudo test -f "$home/Desktop/TestSetup.hs"; then echo "    [ OK ] Desktop/TestSetup.hs"
  else echo "    [FAIL] Desktop/TestSetup.hs missing"; VFAIL=$((VFAIL+1)); fi
  local privileged='^(sudo|admin|wheel|docker|lxd)$'
  # GNOME lab: student has docker on purpose for class (do_student_docker_access).
  [[ "$DESKTOP" == "gnome" && "$acct" == "$STUDENT_ACCOUNT" ]] && privileged='^(sudo|admin|wheel|lxd)$'
  if [[ "$acct" == "$SUDOER_ACCOUNT" ]]; then
    :  # the sudoer is meant to have sudo
  elif id -nG "$acct" | tr ' ' '\n' | grep -Eq "$privileged"; then
    echo "    [FAIL] $acct has privileged supplementary group(s): $(id -nG "$acct")"
    VFAIL=$((VFAIL+1))
  else echo "    [ OK ] no privileged supplementary groups"; fi
  if [[ "$DESKTOP" != "xfce" ]]; then
    :  # the IP screensaver is an XFCE room feature
  elif sudo grep -q 'major-room-saver-text' "$home/.xscreensaver" 2>/dev/null; then
    echo "    [ OK ] IP screensaver (phosphor + online-only IP)"
  else echo "    [FAIL] IP screensaver missing"; VFAIL=$((VFAIL+1)); fi
  # Optional per-account extras (warn only — present for both student & sudoer).
  local extra
  for extra in ".config/tinted-shell" ".fzf.bash" ".venv"; do
    if sudo test -e "$home/$extra"; then echo "    [ OK ] $extra"
    else echo "    [warn] $extra missing (optional)"; VWARN=$((VWARN+1)); fi
  done
}

verify_install() {
  # Ensure global tool dirs are on PATH for these checks regardless of shell.
  export PATH="/usr/local/bin:/usr/local/.ghcup/bin:/usr/local/go/bin:$PATH"

  echo ""
  echo "============================================================"
  echo " STEP RESULTS"
  echo "============================================================"
  local r
  for r in "${STEP_RESULTS[@]}"; do printf "  %-5s  %s\n" "${r%%|*}" "${r#*|}"; done

  echo ""
  echo "============================================================"
  echo " VERIFICATION (CRITICAL)"
  echo "============================================================"
  # Exact-version checks (judge parity — pinned in UBUNTU.md).
  vver  "ghc"      "$GHC_VER"          ghc --version
  vver  "cabal"    "$CABAL_VER"        cabal --version
  vver  "stack"    "$STACK_VER"        stack --version
  vver  "ormolu"   "$ORMOLU_VER"       ormolu --version
  vver  "HLS"      "$HLS_VER"          haskell-language-server-wrapper --version
  vver  "ghcitty"  "$GHCITTY_VER"      ghcitty --version
  vver  "HUnit"    "HUnit-$HUNIT_VER"  sudo ghc-pkg --package-db="$CABAL_PKGDB" list HUnit
  vcrit "HLS typecheck a .hs file"    verify_hls_typecheck
  vcrit "HUnit importable"            sudo ghc -package-db="$GHC_PKGDB" -package-env="$GHC_ENV" -e "import Test.HUnit"
  vcrit "QuickCheck importable"        sudo ghc -package-db="$GHC_PKGDB" -package-env="$GHC_ENV" -e "import Test.QuickCheck"
  vver  "java"   'version "21.'       java -version
  vver  "node"     "v24."              node -v
  vcrit "npm"                         npm -v
  vcrit "npx"                         npx -v
  vver  "bun"      "$BUN_VER"          bun --version
  vcrit "python3"                     python3 --version
  vcrit "mypy"                        mypy --version
  vcrit "Sublime (subl)"             command -v subl
  vcrit "no mail server"             bash -c "! dpkg -s postfix"

  echo ""
  echo " VERIFICATION (OPTIONAL)"
  vver  "go"     "go1.19.13"          /usr/local/go/bin/go version
  if [[ "$DESKTOP" == "gnome" ]]; then
    vcrit "docker"                    docker --version  # needed by course 204212
    vcrit "lazydocker"                lazydocker --version
    vcrit "one Docker daemon (docker-ce only)" verify_one_docker_daemon
    vcrit "${STUDENT_ACCOUNT} in docker group" bash -c "id -nG '${STUDENT_ACCOUNT}' | grep -qw docker"
    vcrit "firewall on"               bash -c "sudo ufw status | grep -q '^Status: active'"
    vcrit "only SSH listens beyond loopback" verify_only_ssh_listens
  elif is_lab_cscmu_machine; then
    echo "  [skip] Skipping Docker verification on cscmu lab machine"
    echo "  [skip] Skipping lazydocker verification on cscmu lab machine"
  else
    vopt  "docker"                    docker --version
    vopt  "lazydocker"                lazydocker --version
  fi
  vopt  "gh"                          gh --version
  vopt  "fzf"                         fzf --version
  vopt  "uv"                          uv --version
  vopt  "bash-completion"             dpkg -s bash-completion
  vopt  "FiraCode font"               bash -c 'fc-list | grep -qi fira'
  vopt  "Iosevka Nerd font"           bash -c 'fc-list | grep -qi iosevka'
  vopt  "ruby"                        ruby --version
  vopt  "swipl ${SWIPL_VER} (prolog)"   bash -c "swipl --version | grep -q 'version ${SWIPL_VER} '"
  vopt  "racket"                      racket --version

  echo ""
  echo " DOT FILES / SETTINGS PER ACCOUNT"
  if [[ "$DESKTOP" == "gnome" ]]; then
    vcrit "GDM autologin -> ${STUDENT_ACCOUNT}" \
      grep -Eq "^[[:space:]]*AutomaticLogin[[:space:]]*=[[:space:]]*${STUDENT_ACCOUNT}[[:space:]]*$" /etc/gdm3/custom.conf
    vcrit "Thai layout seen by ${STUDENT_ACCOUNT}" \
      bash -c "sudo -u '${STUDENT_ACCOUNT}' env HOME='${STUDENT_HOME}' gsettings get org.gnome.desktop.input-sources sources | grep -q \"'th'\""
    vcrit "Built-in wifi off (rfkill + NM unmanaged)" builtin_wifi_off
  elif id student &>/dev/null; then
    echo "  [FAIL] legacy student account still exists"
    VFAIL=$((VFAIL+1))
  else echo "  [ OK ] legacy student account absent"; fi
  if [[ "$DESKTOP" == "gnome" ]]; then
    :  # LightDM checks below are XFCE room only
  elif is_lab_cscmu_machine; then
    # Major-room policy: NO autologin, and the sudoer hidden from the greeter.
    if grep -hE '^autologin-user=' /etc/lightdm/lightdm.conf /etc/lightdm/lightdm.conf.d/*.conf 2>/dev/null | grep -q .; then
      echo "  [FAIL] autologin still set (major-room policy is NO autologin)"; VFAIL=$((VFAIL+1))
    else echo "  [ OK ] no autologin (major-room policy)"; fi
    if grep -q '^SystemAccount=true' "/var/lib/AccountsService/users/${SUDOER_ACCOUNT}" 2>/dev/null; then
      echo "  [ OK ] '${SUDOER_ACCOUNT}' hidden from greeter"
    else echo "  [FAIL] '${SUDOER_ACCOUNT}' not hidden from greeter"; VFAIL=$((VFAIL+1)); fi
  elif grep -hE '^autologin-user=' /etc/lightdm/lightdm.conf /etc/lightdm/lightdm.conf.d/lightdm.conf 2>/dev/null \
      | grep -qv "^autologin-user=${STUDENT_ACCOUNT}$"; then
    echo "  [FAIL] LightDM autologin is not consistently ${STUDENT_ACCOUNT}"
    VFAIL=$((VFAIL+1))
  else echo "  [ OK ] LightDM autologin -> ${STUDENT_ACCOUNT}"; fi
  verify_account "$STUDENT_ACCOUNT"
  [[ "$INSTALLER_PROVISIONED" == "1" ]] && verify_account "$INSTALLER_USER"

  echo ""
  echo "============================================================"
  if [[ "$VFAIL" -eq 0 ]]; then
    echo " RESULT: SUCCESS — all critical checks passed (${VWARN} optional warning(s))."
    echo "============================================================"
    return 0
  else
    echo " RESULT: FAILURE — ${VFAIL} critical check(s) failed (${VWARN} optional warning(s))."
    echo " Review the [FAIL] lines and the STEP RESULTS above."
    echo "============================================================"
    return 1
  fi
}

# ============================================================
# Main
# ============================================================
echo "Ubuntu lab setup — resilient run (continues on errors, verifies at end)."
echo "DESKTOP=${DESKTOP} STUDENT_ACCOUNT=${STUDENT_ACCOUNT} SUDOER_ACCOUNT=${SUDOER_ACCOUNT}"

step "Student account"            setup_student_account
step "Restricted student policy"  do_student_policy
step "System update"              do_system_update
step "Basic tools"                do_basic_tools
step "No mail server"             do_no_mail
step "Programming fonts"          do_fonts
step "uv (Python pkg mgr)"        do_uv
step "Dot files (ubuntu_home)"    install_all_dotfiles
step "ntfy callback mechanism"    do_ntfy_report
step "Python (numpy/pandas)"      do_python
step "Sublime Text"               do_sublime
step "Desktop apps (Brave)"       do_xfce_apps
step "Extra apps (pinta/eza/atril/OnlyOffice)" do_extra_apps
only_on xfce  "XFCE theme (Numix + dark bg)" do_xfce_theme
only_on xfce  "XFCE panel"                 do_xfce_panel
only_on xfce  "Login policy"               do_login_policy
only_on gnome "GDM autologin"              do_gdm_autologin
only_on xfce  "IP screensaver (phosphor)"  do_ip_screensaver
step "iMac function keys"         do_imac_fnkeys
only_on xfce  "Terminal F-keys (byobu)"    do_terminal_accels
only_on xfce  "Thai keyboard layout"       do_keyboard_thai
only_on gnome "Thai keyboard layout (GNOME)" do_keyboard_thai_gnome
only_on xfce  "Panel language indicator"   do_panel_language_indicator
only_on xfce  "ulauncher (Ctrl+Space)"     do_ulauncher
step "Haskell deps"               do_haskell_deps
step "GHC ${GHC_VER}"             do_ghc
step "GHCup"                      do_ghcup
step "Cabal ${CABAL_VER}"         do_cabal
step "Stack ${STACK_VER}"         do_stack
step "HUnit+QuickCheck (global)" do_hunit
step "Ormolu"                     do_ormolu
step "Haskell Language Server"    do_hls
step "ghcitty ${GHCITTY_VER} (204115)" do_ghcitty
step "Java (OpenJDK 21)"          do_java
step "NodeJS 24"                  do_node
step "Bun ${BUN_VER}"              do_bun
step "Go 1.19.13"                 do_go
step "Docker"                     do_docker
step "lazydocker"                 do_lazydocker
only_on gnome "Student Docker access"      do_student_docker_access
step "Veriton slow boot services" do_disable_veriton_slow_boot_services
step "GitHub CLI"                 do_gh
step "Ruby"                       do_ruby
step "SWI-Prolog"                 do_prolog
step "Racket"                     do_racket
step "Restrict SSH to sudoer"     do_ssh_restrict
only_on gnome "Firewall (SSH only)"        do_firewall
only_on xfce  "NetworkManager polkit (student wifi)" do_nm_polkit
only_on gnome "Built-in wifi off"          do_wifi_off

[[ -n "${LAB_DRY_RUN:-}" ]] && exit 0
verify_install
exit $?

# ============================================================
# Profile Synchronization (ensure all boxes identical)
# ============================================================
# Runs after all setup to ensure csmajor profile is consistent
sync_csmajor_profile() {
  echo "    Skipping profile sync (manual step for maintenance)"
  return 0
}
