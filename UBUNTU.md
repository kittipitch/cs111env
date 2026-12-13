# Ubuntu 24.04 Setup Guide

This guide sets up native Ubuntu 24.04 for programming.

> **Note:** If you cannot install local tools, use the **[GitHub Codespaces (CS111 Fundamentals of Programming Template)](https://github.com/codespaces/new?hide_repo_select=true&repo=kittipitch/26cs111codespaces)**.

> **Automated Setup:** You can run the **[ubuntu_user_install.sh](ubuntu_user_install.sh)** script to automate most of these steps.
> It first asks which languages to install (arrow keys, **Space** to tick, **Enter** to start; Haskell is
> ticked, Java, Go, Ruby, Racket and Prolog are optional). Skip the question with
> `INSTALL=haskell,java bash ubuntu_user_install.sh` (or `INSTALL=all`).

## Table of Contents

- [System Setup](#system-setup)
- [Basic Tools](#basic-tools)
- [Sublime Text](#sublime-text)
- [Python](#python)
- [Haskell](#haskell)
- [Java](#java)
- [C/C++](#cc)
- [NodeJS](#nodejs)
- [Go](#go)
- [Additional Tools](#additional-tools)
- [Ruby, Prolog, Racket (Lab Languages)](#lab-languages-optional)
- [Appendices](#appendices)

---

## System Setup

### 1. Update system

This updates Ubuntu before we install programming tools.

```bash
sudo apt update && sudo apt upgrade -y
```

### 2. Install basic tools

These are common tools used by Python, Haskell, and command-line programs.

```bash
sudo apt install -y tar zip unzip git build-essential bash-completion xz-utils python3-pip python3-venv pipenv pipx tmux byobu mypy dos2unix xclip vim neovim bat wget curl gnupg ca-certificates kdiff3
# emacs-nox would otherwise add a mail server that this course does not need
sudo apt install -y --no-install-recommends emacs-nox
```

### 3. Install basic dot files

These settings make the terminal easier to use in this course.

```bash
rm -rf /tmp/temp
git clone --depth 1 https://github.com/kittipitch/ubuntu_home.git /tmp/temp
cd /tmp/temp/
# Back up what you already have, then replace it (rm first: cp would
# write through a file that is a link)
BAK=~/.dotfiles_backup_$(date +%s) && mkdir -p $BAK
for f in .bashrc .bash_profile .bash_aliases .dircolors .gitconfig .byobu .emacs.d; do
  [ -e /tmp/temp/$f ] || continue
  [ -e ~/$f ] && { cp -aH ~/$f $BAK/ || continue; }
  rm -rf ~/$f && cp -r /tmp/temp/$f ~/
done
mkdir -p ~/.config && cp -r /tmp/temp/.config/. ~/.config/
source ~/.bash_profile
cd
```

### 4. Install programming fonts

```bash
# Install font manager
sudo apt install fonts-firacode
# Or optionally install IosevkaTerm Nerd Font
mkdir -p ~/Downloads && cd ~/Downloads
wget https://github.com/ryanoasis/nerd-fonts/releases/download/v3.2.1/IosevkaTerm.zip -O IosevkaTerm.zip
# -o: overwrite without asking if you run this step a second time
unzip -o IosevkaTerm.zip -d iosevka
sudo mkdir -p /usr/share/fonts/truetype/iosevka/
sudo install -m 644 iosevka/*.ttf /usr/share/fonts/truetype/iosevka/
sudo fc-cache -f -v
dconf write /org/gnome/terminal/legacy/profiles:/:b1dcc9dd-5262-4d8d-a863-c897e6d979b9/font "'IosevkaTerm Nerd Font Mono 15'"
dconf write /org/gnome/terminal/legacy/profiles:/:b1dcc9dd-5262-4d8d-a863-c897e6d979b9/use-system-font false
```

---

## Basic Tools

### 5. Install Base16 color scheme

```bash
git clone https://github.com/tinted-theming/tinted-shell.git "$HOME"/.config/tinted-shell
```

### 6. Check Python

```bash
python3 --version
```

### 7. Install uv

`uv` is a fast Python package manager. It helps install Python packages quickly and safely.

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
source ~/.bashrc
```

---

## Sublime Text

### 8. Install Sublime Text 4

Sublime Text is the editor used in this guide.

Download: <https://www.sublimetext.com/download>

### 9. Configure Sublime Text for Python

Make Sublime Text use 4 spaces for Python:

1. Create a `hello.py` file
2. Add content:

   ```python
   #!/usr/bin/env python3
   print("Hello world!!")
   ```

3. Save, then go to **Preferences → Settings - Syntax Specific**
4. Add:

   ```json
   {
      "tab_size": 4,
      "translate_tabs_to_spaces": true,
   }
   ```

5. Save (Ctrl+S)

### 10. Configure Git (Global)

Ensure your Git identity is set up correctly:

```bash
git config --global user.name "Your Name"
git config --global user.email "your.email@example.com"
```

### 11. Exit Editors (Misc)

If you are stuck in a terminal editor:

- **nano**: Press **Ctrl + X**, then **Y**, then **Enter** to save and exit.
- **emacs**: Press **Ctrl + X**, then **Ctrl + C** to exit.
- **vim**: Press **Esc**, then type `:q!` and press **Enter** to exit without saving.

### 12. Test Python

Create `hello.py`:

```python
print("Hello world!!")
```

Run:

```bash
python3 hello.py
```

### 13. Installing and Configuring mypy on Sublime Text

Static type checking helps find Python mistakes before you run the program.

#### 13.1 Verify mypy installation

`mypy` was already installed in **Step 2** (Installing basic tools). You can verify it now in your terminal:

```bash
mypy --version
```

If it shows a version, go to the next step. If not, install it now:

```bash
sudo apt update && sudo apt install -y mypy
```

#### 13.2 Install SublimeLinter and SublimeLinter-mypy

SublimeLinter shows Python type errors inside Sublime Text.

0. **First install Package Control** if it is not there yet: **Ctrl + Shift + P**, type
   "Install Package Control" and hit Enter. (Without it, the commands below do not exist.)
1. **Ctrl + Shift + P** → "Package Control: Add Repository"
- Paste: `https://github.com/SublimeLinter/SublimeLinter`
- Hit Enter

2. **Add Repository** again but this time is for SublimeLinter-mypy
- **Ctrl + Shift + P** → "Package Control: Add Repository"
- Paste: `https://github.com/SublimeLinter/SublimeLinter-mypy`
- Hit Enter

3. **Ctrl + Shift + P** → "Package Control: Install Package"
<img src="images/common/img05_common_sublime_install_package_control.png" alt="Sublime Linter 1" width="600">

4. Type "SublimeLinter" and hit Enter.
<img src="images/common/img32_common_sublime_install_linter.png" alt="Sublime Linter 3" width="600">

5. **Ctrl + Shift + P** → "Package Control: Install Package"
6. Type "SublimeLinter-mypy" and hit Enter.
<img src="images/common/img33_common_sublime_install_linter_mypy.png" alt="Sublime Linter 4" width="600">

#### 13.3 Configure SublimeLinter

Go to **Preferences → Package Settings → SublimeLinter → Settings** and add to the right panel:

<img src="images/common/img30_common_sublime_linter_menu.png" alt="Sublime Linter Menu" width="600">

```json
{
  "linters": {
    "mypy": {
      "disable": false,
      "executable": ["mypy"],
      "args": ["--ignore-missing-imports"],
      "python": "3.12"
    }
  }
}
```

#### 13.4 Verify it works

To check that `mypy` works:

1. Create a `test_mypy.py` file in Sublime Text:

   ```python
   #!/usr/bin/env python3

   def hello() -> str:
       return 10
   ```

2. **Save the file.** You should immediately see a red dot or error underline.
3. Hover over the error to see the `mypy` message: **"Incompatible return value type (got 'int', expected 'str')"**, as shown below.

   <img src="images/windows/img62_win_mypy_verify.png" alt="mypy Verify" width="600">

4. Change `return 10` to `return "hello"` and save — the error should disappear.

### 14. Installing Terminus on Sublime Text

Terminus adds a terminal inside Sublime Text. You can run commands without changing windows.

#### 14.1 Install Package Control

- **Ctrl + Shift + P**
- Type "Install Package Control" and hit Enter (skip if you already did this in the SublimeLinter step)

#### 14.2 Add Package Control Channel (if needed)

- **Ctrl + Shift + P**
- Type "Package Control: Add Channel" and hit Enter
- Paste: `https://packages.sublimetext.io/channel.json`
- Hit Enter

#### 14.3 Install Terminus

Terminus is the Sublime Text package that opens the terminal panel.

- **Ctrl + Shift + P**
- Type "Package Control: Install Package" and hit Enter
- Type "Terminus" and hit Enter

<img src="images/common/img05_common_sublime_install_package_control.png" alt="Terminus 1" width="600">

<img src="images/common/img10_common_sublime_install_terminus.png" alt="Terminus 2" width="600">

#### 14.4 Satisfy Libraries

- **Ctrl + Shift + P**
- Type "**Package Control: Satisfy Libraries**" and hit Enter

> Older guides call this **Satisfy Dependencies**. Package Control 4 renamed it; the old name no longer exists.

#### 14.5 Configure Terminus

- Go to **Preferences → Package Settings → Terminus → Settings**

<img src="images/common/img55_common_sublime_package_settings_menu.png" alt="Terminus Config 1" width="600">

<img src="images/common/img27_common_sublime_terminus_settings.png" alt="Terminus Config 3" width="600">

- Edit the right panel and add:

```json
{
    "default_config": {
        "linux": "Bash",
        "osx": "Zsh",
        "windows": "Command Prompt"
    }
}
```

#### 14.6 Set keyboard shortcuts

- Go to **Preferences → Key Bindings**

<img src="images/windows/img26_win_sublime_settings_menu.png" alt="Terminus Keybindings 2" width="600">

<img src="images/common/img53_common_sublime_terminus_keybindings.png" alt="Terminus Keybindings 3" width="600">

- Edit the right panel and add:

```json
[
  {
    "keys": ["alt+`"],
    "command": "toggle_terminus_panel",
    "args": {
      "config_name": null,
      "cwd": "${file_path:${folder}}"
    }
  }
]
```

#### 14.7 Ubuntu only - disable conflicting shortcut

This command ensures the OS doesn't intercept **Alt + `** (which is normally used to switch between windows of the same application).

```bash
gsettings set org.gnome.desktop.wm.keybindings switch-group "['<Super>Above_Tab']"
```

#### 14.8 Restart Sublime Text

Now you can use **Alt + `** to open a bash terminal in Sublime Text.

<img src="images/nix/img40_nix_terminus_terminal.png" alt="Terminus Terminal" width="600">

---

## Haskell

### 15. Haskell Setup via GHCup

GHCup installs and manages Haskell tools.
It installs GHC, which is the Haskell compiler.

1. Install dependencies:

   ```bash
   sudo apt install build-essential curl libffi-dev libffi8 libgmp-dev libgmp10 libncurses-dev pkg-config
   ```

2. Open your terminal and run:

   ```bash
   curl --proto '=https' --tlsv1.2 -sSf https://get-ghcup.haskell.org | sh
   ```

3. During the installation, answer `y` (Yes) to most questions, except:
   - **Base channel**: select `g` (GHCup maintained)
   - **Pre-releases / Cross channel**: answer `n` (No)
   - **PATH**: select `a` (Append) or `p` (Prepend)

4. Once completed, load the new PATH:

   ```bash
   source ~/.bashrc
   ```

5. Verify the installation:

   ```bash
   ghcup --version
   ghc --version
   ```

6. Install the course versions of `stack`, Haskell Language Server, and `HUnit`:

   The autojudge uses fixed software versions. We install the same versions here so your computer behaves like the judge. `stack` builds Haskell packages. Haskell Language Server gives editor errors and hints. `HUnit` is used for Haskell tests.

   ```bash
   ghcup install ghc 9.6.7
   ghcup set ghc 9.6.7
   ghcup install cabal 3.16.1.0
   ghcup set cabal 3.16.1.0
   ghcup install stack 3.7.1
   ghcup set stack 3.7.1
   ghcup install hls 2.14.0.0
   ghcup set hls 2.14.0.0
   cabal update
   cabal install --lib HUnit-1.6.2.0 --constraint='call-stack ==0.4.0' --force-reinstalls
   cabal install --lib QuickCheck-2.14.3 \
     --constraint='containers installed' --constraint='bytestring installed' \
     --constraint='directory installed' --constraint='mtl installed' --constraint='stm installed' \
     --constraint='splitmix ==0.1.3.2' --constraint='random ==1.2.1.3' \
     --force-reinstalls
   ```

### 16. Configure Sublime Text for Haskell

This setup is **mandatory** for CS115. It gives Sublime Text Haskell formatting and error checking.

1. **Install Ormolu** (the Haskell code formatter) using stack:

   Ormolu formats Haskell code so everyone uses the same style.

   ```bash
   stack install ormolu-0.7.2.0 --resolver lts-22.44
   ```
   > Note: the version (0.7.2.0) is what matters — the same version is also
   > installed system-wide via `cabal` on lab machines, so formatting output is
   > identical everywhere. Do not mix ormolu versions across machines.

   Check that Haskell Language Server and Ormolu are available:

   ```bash
   source ~/.ghcup/env
   haskell-language-server-wrapper --version
   ormolu --version
   ```

2. Make Sublime Text use 2 spaces for Haskell indentation:
   - Save a blank file as `test.hs`. This tells Sublime Text that the file is Haskell.
   - Go to **Preferences → Settings - Syntax Specific**.
   - Add the following configuration:

   ```json
   {
      "tab_size": 2,
      "translate_tabs_to_spaces": true
   }
   ```

3. Install LSP in Sublime Text:

   LSP lets Sublime Text talk to Haskell Language Server.

   - Press **Ctrl + Shift + P**
   - Select **Package Control: Install Package**
   - Search for and install **LSP**

   > **Can't find LSP in the list?** **Install Package** hides packages that are
   > already installed, so typing `LSP` shows only `LSP-...` add-ons. (Lab machines and
   > `ubuntu_user_install.sh` install LSP for you.)
   >
   > <img src="images/nix/img64_nix_sublime_install_package_lsp_absent.png" alt="Install Package hides installed LSP" width="600">
   >
   > 1. **Ctrl + Shift + P** → **Package Control: List Packages**. If LSP is listed, it is
   >    installed: go on to the next step.
   >
   >    <img src="images/nix/img63_nix_sublime_list_packages_lsp.png" alt="List Packages shows LSP installed" width="600">
   >
   > 2. Not listed, or LSP never starts on a `.hs` file? Run **Package Control: Satisfy
   >    Packages**, then **Package Control: Satisfy Libraries**, then restart Sublime Text.
   >    Right after a Package Control upgrade it may say *"Dependencies have just been
   >    migrated to python libraries. You may need to restart"*: restart, and restart once
   >    more if needed, until the status bar shows `LSP: haskell-language-server` on a `.hs` file.
   > 3. Still nothing? Open **View → Show Console** and send the red error lines to your TA.

4. Configure LSP for Haskell:
   - Open command palette again and select **Preferences: LSP Settings**
   - Add the following configuration:

   ```json
   // Settings in here override those in "LSP/LSP.sublime-settings"

   {
     "lsp_format_on_save": true,

     "clients": {
       "haskell-language-server": {
         "enabled": true,
         "command": [
           "bash",
           "-c",
           "source ~/.ghcup/env && haskell-language-server-wrapper --lsp"
         ],
         "selector": "source.haskell",
         "settings": {
           "haskell.formattingProvider": "ormolu"
         }
       }
     }
   }
   ```

   > **Note:** This command loads GHCup first, then starts Haskell Language Server. HLS gives Sublime Text Haskell errors and formatting. The separate `ormolu` install above gives you the course version of the command-line formatter.

5. Restart Sublime Text, or open the command palette and run **LSP: Restart Servers**.

### 17. Create and Run a Haskell File (Hello World)

1. Create a `Hello.hs` file in Sublime Text:

   This checks that GHC can run a simple Haskell program.

   ```haskell
   main :: IO ()
   main = putStrLn "Hello Haskell!!"
   ```

2. Run the file:

   ```bash
   runghc Hello.hs
   ```

### 18. Verify Ormolu and LSP

After the basic test works, create `TestSetup.hs` to test LSP.
This checks formatting and error messages inside Sublime Text.

1. Create a `TestSetup.hs` file in Sublime Text:

   ```haskell
   -- 1. Test LSP formatting (Ormolu):
   --    Try to mess up indentation or remove spaces around '=',
   --    then save the file. It should auto-format on save.
   x = 1 + 2

   -- Intentional type error to test LSP - uncomment
   -- badValue :: Int
   -- badValue = "this is not an int"

   main :: IO ()
   main = putStrLn "LSP is working!"
   ```

2. **Save the file** and check if it auto-formats.
3. Remove the `--` before the `badValue` lines and save. You should see a red error underline or dot. Move your mouse over it to see the error message.

   <img src="images/nix/img61_nix_haskell_lsp_verify.png" alt="Haskell LSP Verify" width="600">

4. Add the `--` back and save the file. The error should disappear.
5. Move your mouse over a function name such as `putStrLn`. LSP shows its type
   and documentation. The status bar at the bottom should say
   `LSP: haskell-language-server`.

   <img src="images/nix/img65_nix_haskell_lsp_hover.png" alt="Haskell LSP hover" width="600">
6. Run the file:

   ```bash
   runghc TestSetup.hs
   ```

### 18.1 Install ghcitty (required for 204115)

[ghcitty](https://github.com/mattlianje/ghcitty) is a friendlier `ghci`: tab
completion with types, syntax highlighting, hints as you type and
auto-saved sessions. **CS115 uses it in class, so every CS115 student needs
it.** It is a small Rust program, so there is no `cabal` or `stack` way to
install it. Run **one** of the two methods below, once. Both borrow a temporary
Rust toolchain (about 700 MB of disk and 1-2 minutes while it builds), keep only
the 3 MB `ghcitty` program and delete Rust again.

**Method 1: without `sudo` (recommended; it also works on a computer where you
have no admin rights).** Installs for your own account in `~/.local/bin`.
**Want to keep Rust** (for example to learn Rust or build other Rust programs)?
Run `export KEEP_RUST=1` first: the block then installs Rust normally into
`~/.cargo` and `~/.rustup` (about 600 MB) and leaves it there.
It needs GHC from Step 15. If you ran `ubuntu_user_install.sh`, ghcitty is
already installed: just check it with the last line of the block.

```bash
(
  set -e
  if [ "${KEEP_RUST:-0}" = 1 ]; then      # keep Rust: normal install in ~/.cargo and ~/.rustup
    export RUSTUP_HOME="$HOME/.rustup" CARGO_HOME="$HOME/.cargo"; PATHFLAG=""
  else                                     # default: temporary Rust, deleted at the end
    export RUSTUP_HOME="$(mktemp -d)" CARGO_HOME="$(mktemp -d)"; PATHFLAG="--no-modify-path"
    trap 'rm -rf "$RUSTUP_HOME" "$CARGO_HOME"' EXIT
  fi
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal $PATHFLAG
  . "$CARGO_HOME/env"
  cargo install ghcitty --version 0.6.0 --locked
  mkdir -p "$HOME/.local/bin"
  cp "$CARGO_HOME/bin/ghcitty" "$HOME/.local/bin/ghcitty"
)
~/.local/bin/ghcitty --version
```

**Method 2: with `sudo`, for every account on this computer** (for example a
shared lab machine, so each user does not build their own). Installs into
`/usr/local/bin`. Rust is always deleted again here.

```bash
(
  set -e
  export RUSTUP_HOME="$(mktemp -d)" CARGO_HOME="$(mktemp -d)"
  trap 'rm -rf "$RUSTUP_HOME" "$CARGO_HOME"' EXIT
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --no-modify-path
  . "$CARGO_HOME/env"
  cargo install ghcitty --version 0.6.0 --locked
  sudo install -m 755 "$CARGO_HOME/bin/ghcitty" /usr/local/bin/ghcitty
)
/usr/local/bin/ghcitty --version
```

Either way it must print `ghcitty 0.6.0`. Then use it wherever you would type `ghci`:

```bash
ghcitty                          # interactive REPL (auto-detects stack/cabal projects)
ghcitty eval "map (+1) [1,2,3]"  # one-shot, prints value + type
ghcitty --continue               # restore the last session
```

If a new terminal says `ghcitty: command not found`, `~/.local/bin` is not on
your `PATH` yet: log out and back in, or run `export PATH="$HOME/.local/bin:$PATH"`.
To remove it: `rm ~/.local/bin/ghcitty` (Method 1) or `sudo rm /usr/local/bin/ghcitty` (Method 2).

#### Typing an expression over several lines in `ghcitty`

`ghcitty` continues most unfinished input by itself with plain Enter, in any
terminal. It does **not** do this for guards or for several equations (see the third bullet):

- A line that ends with `=`, `do`, `where` or `of`, or that has an unclosed `(`, `[` or `{`,
  continues on the next line. Press Enter on an **empty line** to run it.
- `:{` on a line of its own starts a block and `:}` ends it, exactly as in `ghci`.
- **Guards and functions with several equations are NOT detected**: the first line (`f x`) has
  no trailing `=`, so Enter runs it and the next `| x > 0 = ...` line is a parse error. Wrap them
  in `:{` ... `:}` (or press the new-line key below at the end of each line). The same goes for
  a function written as several equations (`f 0 = 1` then `f n = ...`): typed line by line,
  the last line replaces the first, so use `:{` ... `:}`. A guard written on one line
  (`f x | x > 0 = 1 | otherwise = 0`) and a type signature on its own line before the
  definition (`sq :: Int -> Int`, Enter, `sq x = x * x`) work with plain Enter.

```text
λ> f x =
     x * 2
                      <- empty line: runs it
λ> f 21
42  :: Num a => a
```

**A key for a new line.** When `ghcitty` thinks the line is already complete (for example after a
trailing `+`), a special key inserts a new line without running it. Which key depends on your terminal:

| Terminal | New-line key |
|---|---|
| GNOME Terminal (the default Terminal) | **Alt+Enter** (left Alt, at the end of the line). It also works inside byobu. |
| Other VTE terminals (Ptyxis, Terminator, Tilix) | the same: **Alt+Enter** |

**Shift+Enter does not work** on these terminals: they send the same key code for Enter and
Shift+Enter, so `ghcitty` cannot tell them apart and the line runs early (a parse error appears).
Ctrl+J does not work either. If a line ran early, retype it with `:{` ... `:}` or Alt+Enter.

**You already have a `~/.byobu/.tmux.conf` from an earlier semester?** Nothing to change: Alt+Enter and
`:{` ... `:}` work with it. The extra three lines for Shift+Enter inside byobu (see the optional paragraph
in [MACOS.md](MACOS.md)) only help terminals that can send Shift+Enter, such as WezTerm or Ghostty; they do
nothing in GNOME Terminal.

---

## Java

### 19. Java Setup

#### 19.1 Install JDK 21

```bash
sudo apt install openjdk-21-jdk
```

#### 19.2 Check Java version

```bash
java -version
```

#### 19.3 Create Java file

`Hello.java`:

```java
public class Hello {
    public static void main(String[] args) {
        System.out.println("Hello world!!");
    }
}
```

#### 19.4 Compile and Run

```bash
javac Hello.java
java Hello
```

---

## C/C++

### 20. C/C++ Setup

#### 20.1 Install build-essential

```bash
sudo apt install build-essential
```

#### 20.2 Check g++ version

```bash
g++ --version
```

#### 20.3 Create C++ file

`hello.cpp`:

```cpp
#include <iostream>
using namespace std;

int main() {
    cout << "Hello world!!" << endl;
    return 0;
}
```

#### 20.4 Compile and Run

```bash
g++ -o hello hello.cpp
./hello
```

---

## NodeJS

### 21. NodeJS Setup

**Install prerequisites:**

```bash
sudo apt install curl gnupg ca-certificates
```

**Create keyrings directory:**

```bash
sudo mkdir -p /etc/apt/keyrings
```

**Add NodeSource repository for Node.js 24 LTS:**

```bash
curl -fsSL https://deb.nodesource.com/setup_24.x | sudo -E bash -
```

**Install NodeJS:**

```bash
sudo apt install nodejs
```

**Check NodeJS, npm, and npx** (the `nodejs` package includes `npm` and `npx`):

```bash
node -v   # Should start with v24.
npm -v
npx -v
```

**Install Bun 1.3.14 (alongside NodeJS):**

```bash
[[ -d ~/Downloads ]] || mkdir ~/Downloads
cd ~/Downloads
wget https://github.com/oven-sh/bun/releases/download/bun-v1.3.14/bun-linux-x64.zip -O bun-linux-x64.zip
unzip -o bun-linux-x64.zip
sudo cp bun-linux-x64/bun /usr/local/bin/
bun --version  # Should show 1.3.14
```

## Go

### 22. Go Setup

**Download Go 1.19.13:**

```bash
wget https://go.dev/dl/go1.19.13.linux-amd64.tar.gz -O go1.19.13.linux-amd64.tar.gz
```

**Remove old installations:**

```bash
sudo rm -rf /usr/local/go
```

**Install Go:**

```bash
sudo tar -C /usr/local -xzf go1.19.13.linux-amd64.tar.gz
```

**Add to PATH** (`~/.bashrc`):

```bash
export PATH=$PATH:/usr/local/go/bin
```

**Check version:**

```bash
go version
```

### 23. Hello World in Go

`hello.go`:

```go
package main

import "fmt"

func main() {
    fmt.Println("Hello world!")
}
```

**Run:**

```bash
go run hello.go
```

---

## Additional Tools

### 24. VSCode Installation

- Download: <https://code.visualstudio.com/download>
- Install via `.deb` package

### 25. Install Docker

```bash
# Add Docker repo
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Run docker as yourself, without sudo
sudo usermod -aG docker $USER
```

> [!IMPORTANT]
> **Log out and log back in** after `usermod` — a new terminal window is not enough,
> because group membership is attached when you log in. Then check it worked:
>
> ```bash
> docker run --rm hello-world
> ```
>
> That must succeed **without `sudo`**. Course tooling and lab graders run
> `docker compose` as your normal user, so if this still needs `sudo`, they will fail.

### 26. Install lazydocker

**lazydocker** gives Docker a terminal screen. You do not need Docker Desktop for this.

```bash
[[ -d ~/Downloads ]] || mkdir ~/Downloads
cd ~/Downloads
LAZYDOCKER_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazydocker/releases/latest" | grep -Po '"tag_name": "v\K[^"]*')
curl -sLo lazydocker.tar.gz "https://github.com/jesseduffield/lazydocker/releases/latest/download/lazydocker_${LAZYDOCKER_VERSION}_Linux_x86_64.tar.gz"
tar xfz lazydocker.tar.gz
sudo mv lazydocker /usr/local/bin
```

> [!NOTE]
> On an ARM machine (Raspberry Pi, ARM VM — check with `uname -m`, which prints
> `aarch64`), that URL is the wrong architecture: swap `Linux_x86_64` for
> `Linux_arm64` in the `curl` line.

### 27. Install fzf

```bash
git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf && yes | ~/.fzf/install
```

### 28. Install Clean Utility (Optional)

```bash
[[ -d ~/Downloads ]] || mkdir ~/Downloads
cd ~/Downloads
wget -O clean.tar.bz2 https://sourceforge.net/projects/clean/files/clean/3.4/clean-3.4.tar.bz2/download
tar xvf clean.tar.bz2
cd clean-3.4
make all CFLAGS="-O -std=gnu17"
sudo make install
cd
```

### 29. Install GitHub CLI

```bash
sudo apt update && sudo apt install -y gh
```

---

## Lab Languages (Optional)

These languages are installed by the installer script only when
`LAB_MACHINE=true` (lab machines). Follow these steps if you need them on a
personal machine, e.g. for a course that uses them:

- **Ruby** — used by **204315**
- **SWI-Prolog** — used by **204315** and **204271**
- **Racket** — used by **204315** (Scheme)

### 30. Install Ruby (204315)

```bash
sudo apt update && sudo apt install -y ruby
```

Verify:

```bash
ruby --version
```

On Ubuntu 24.04 this installs Ruby 3.2.3, matching the CS department's
CMS grader exactly (`ruby 3.2.3 (2024-01-18 revision 52bb2ac0a)`).

### 31. Install SWI-Prolog (204315, 204271)

SWI-Prolog **10.0.2** is the version on the lab machines and the CS
department's CMS grader. The SWI-Prolog PPA keeps moving to newer versions
and removes old ones, so 10.0.2 is kept as two `.deb` files in this
guide's [GitHub release](https://github.com/kittipitch/cs111env/releases/tag/swi-prolog-10.0.2).

```bash
cd ~/Downloads
REL=https://github.com/kittipitch/cs111env/releases/download/swi-prolog-10.0.2
wget $REL/swi-prolog-nox_10.0.2-1-gb8d8f931a-nobleppa2_amd64.deb
wget $REL/swi-prolog_10.0.2-1-gb8d8f931a-nobleppa2_amd64.deb
wget $REL/SHA256SUMS
sha256sum -c SHA256SUMS
sudo apt install -y ./swi-prolog-nox_10.0.2-1-gb8d8f931a-nobleppa2_amd64.deb ./swi-prolog_10.0.2-1-gb8d8f931a-nobleppa2_amd64.deb
sudo apt-mark hold swi-prolog swi-prolog-nox
cd ~
```

`apt-mark hold` stops a later `apt upgrade` from replacing it. No internet
on the machine? Copy the three files over on a USB drive and run the same
`sha256sum` and `apt install` lines from that folder.

Verify:

```bash
swipl --version
# SWI-Prolog version 10.0.2 for x86_64-linux
```

> These files are for **Ubuntu 24.04** only. On another Ubuntu release, use
> the PPA instead (`sudo apt-add-repository -y ppa:swi-prolog/stable &&
> sudo apt update && sudo apt install -y swi-prolog`); you get a newer
> version than the grader's, which works for coursework.

### 32. Install Racket 8.12 (minimal, BC) (204315)

```bash
[[ -d ~/Downloads ]] || mkdir ~/Downloads
cd ~/Downloads
wget -q https://download.racket-lang.org/releases/8.12/installers/racket-minimal-8.12-x86_64-linux-bc.sh
chmod +x racket-minimal-8.12-x86_64-linux-bc.sh
sudo bash ./racket-minimal-8.12-x86_64-linux-bc.sh
sudo ln -s /usr/racket/bin/* /usr/local/bin/
cd ~
```

Press Enter at the installer's prompts to accept the defaults (`/usr/racket`).

Verify:

```bash
racket --version
```

---

## Appendices

### Appendix A: Install Code Formatter for Python on VSCode

1. **Install autopep8:**

   ```bash
   pipx install autopep8
   ```

2. **Configure VSCode settings:**

   ```bash
   code ~/.config/Code/User/settings.json
   ```

   Or edit via: **Settings → Open Settings (JSON)**

3. **Edit the file and add:**

   ```json
   {
       "python.defaultInterpreterPath": "/usr/bin/python3",
       "python.formatting.provider": "autopep8",
       "[python]": {
           "editor.tabSize": 4,
           "editor.insertSpaces": true,
           "editor.formatOnSave": true
       }
   }
   ```

---

## Useful Tips

### Opening Terminal at current directory

Right-click → "Open in Terminal"

---

*For issues or questions, refer to your course-specific instructions or wiki.*
