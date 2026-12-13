# macOS Setup Guide

This guide sets up macOS, Sublime Text, Python, and Haskell.

> **Note:** If you cannot install local tools, use the **[GitHub Codespaces (CS111 Fundamentals of Programming Template)](https://github.com/codespaces/new?hide_repo_select=true&repo=kittipitch/26cs111codespaces)**.

## Table of Contents

- [Resources](#resources)
- [System Setup](#system-setup)
- [Python 3.12](#python-312)
- [Sublime Text](#sublime-text)
- [mypy & Terminus](#mypy--terminus)
- [Haskell](#haskell)
- [Other Languages](#other-languages)
- [Additional Tools](#additional-tools)

---

## Resources

- **CS Wiki**: cs-wiki101
- **Homebrew**: <https://brew.sh>
- **GitHub**: [instructions](https://docs.github.com)

---

## Install everything with one script

[`macos_user_install.sh`](macos_user_install.sh) runs the steps in this guide for you, except for the Sublime Text package setup in steps 9, 13, 14 and 16. It works with the `bash` your Mac already has, so you do not need to upgrade anything first. You may be asked for your password once, by Homebrew.

```bash
curl -fsSLO https://raw.githubusercontent.com/kittipitch/cs111env/main/macos_user_install.sh
bash macos_user_install.sh
```

It is safe to run again. It does not upgrade what you already have, and it does not overwrite your dot files. If Haskell later fails to compile with a `gcc: error: unrecognized command-line option '--target'` message, run the script again — its **GHC gcc shadow fix** step repairs GHC's settings automatically. To follow the steps by hand instead, continue below.

## System Setup

### 1. Install Homebrew

Homebrew installs programming tools on macOS. We use it so students can install the same tools with the same commands.

If you haven't already, install Homebrew:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Then make `brew` available in every new terminal:

```bash
# For Apple Silicon (M1/M2/M3):
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zshrc
# OR for Intel Macs:
# echo 'eval "$(/usr/local/bin/brew shellenv)"' >> ~/.zshrc

source ~/.zshrc
```

### 2. Install basic tools

These are common tools used by Python, Haskell, and command-line programs.

```bash
brew install git bash-completion tmux byobu coreutils pipx pipenv wget curl gnupg mypy bat vim neovim emacs dos2unix kdiff3
```

### 3. Install basic dot files

These settings make the terminal easier to use in this course.

```bash
rm -rf /tmp/temp
git clone --depth 1 https://github.com/kittipitch/ubuntu_home.git /tmp/temp
cd /tmp/temp/
# -n keeps a file you already have
cp -n .dircolors .gitconfig ~/
cp -rn .emacs.d ~/
cd
```

> **Note:** A Mac terminal uses `zsh`, which reads `~/.zshrc` and not `~/.bash_profile`. That is why this guide adds settings to `~/.zshrc`.

### 4. Install programming fonts

```bash
brew install --cask font-fira-code font-iosevka-nerd-font
```

### 5. Install Base16 color scheme

```bash
git clone https://github.com/tinted-theming/tinted-shell.git "$HOME"/.config/tinted-shell
```

---

## Python 3.12

### 6. Python 3.12

macOS comes with a system Python, but we need 3.12 specifically.

> **Why this matters:** macOS includes its own Python 3 (which changes with OS updates), and Homebrew may install newer versions (3.13, 3.14, etc.). CS courses require **Python 3.12** specifically. These steps ensure `python3` always points to 3.12.

#### Option 1: Using Homebrew (recommended)

```bash
brew install python@3.12
```

Add Python 3.12 to the **front** of your PATH. This ensures `python3` and `pip3` point to the 3.12 version:

```bash
# For Apple Silicon (M1/M2/M3):
echo 'export PATH="/opt/homebrew/opt/python@3.12/libexec/bin:$PATH"' >> ~/.zshrc

# OR for Intel Macs:
# echo 'export PATH="/usr/local/opt/python@3.12/libexec/bin:$PATH"' >> ~/.zshrc

source ~/.zshrc
```

**Immediately verify:**

```bash
python3 --version   # MUST show Python 3.12.x
which python3       # Should show .../python@3.12/libexec/bin/python3
pip3 --version      # Should reference 3.12
```

#### Option 2: Official installer

Download the macOS installer from <https://www.python.org/downloads/> and choose a **Python 3.12.x** release. Do not choose Python 3.13 or newer for this course.

After installing, add aliases to your shell (more reliable than symlinks):

```bash
echo 'alias python3=/usr/local/bin/python3.12' >> ~/.zshrc
echo 'alias pip3=/usr/local/bin/pip3.12' >> ~/.zshrc
source ~/.zshrc
```

**Verify:**

```bash
python3 --version   # MUST show Python 3.12.x
which python3       # Should show /usr/local/bin/python3.12
```

### 7. Install uv

`uv` is a fast Python package manager. It helps install Python packages quickly and safely.

```bash
brew install uv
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

3. Save, then go to **Settings... → Settings - Syntax Specific**
4. Add:

   ```json
   {
      "tab_size": 4,
      "translate_tabs_to_spaces": true,
   }
   ```

5. Save (⌘ + S)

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

---

## mypy & Terminus

### 13. Installing and Configuring mypy on Sublime Text

Static type checking helps find Python mistakes before you run the program.

#### 13.1 Verify mypy installation

`mypy` was already installed in **Step 2** (Installing basic tools). You can verify it now in your terminal:

```bash
mypy --version
```

#### 13.2 Install SublimeLinter and SublimeLinter-mypy

SublimeLinter shows Python type errors inside Sublime Text.

0. **First install Package Control** if it is not there yet: **⌘ + Shift + P**, type
   "Install Package Control" and hit Enter. (Without it, the commands below do not exist.)
1. **⌘ + Shift + P** → "Package Control: Add Repository"
- Paste: `https://github.com/SublimeLinter/SublimeLinter`
- Hit Enter

2. **Add Repository** again but this time is for SublimeLinter-mypy
- **⌘ + Shift + P** → "Package Control: Add Repository"
- Paste: `https://github.com/SublimeLinter/SublimeLinter-mypy`
- Hit Enter

3. **⌘ + Shift + P** → "Package Control: Install Package"
<img src="images/common/img05_common_sublime_install_package_control.png" alt="Sublime Linter 1" width="600">

4. Type "SublimeLinter" and hit Enter.
<img src="images/common/img32_common_sublime_install_linter.png" alt="Sublime Linter 3" width="600">

5. **⌘ + Shift + P** → "Package Control: Install Package"
6. Type "SublimeLinter-mypy" and hit Enter.
<img src="images/common/img33_common_sublime_install_linter_mypy.png" alt="Sublime Linter 4" width="600">

#### 13.3 Configure SublimeLinter

Go to **Settings... → Package Settings → SublimeLinter → Settings** and add to the right panel:

<img src="images/macos/img47_macos_sublime_linter_menu.png" alt="Sublime Linter Menu" width="600">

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

To verify that `mypy` is correctly configured:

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

- **⌘ + Shift + P**
- Type "Install Package Control" and hit Enter (skip if you already did this in the SublimeLinter step)

#### 14.2 Add Package Control Channel (if needed)

- **⌘ + Shift + P**
- Type "Package Control: Add Channel" and hit Enter
- Paste: `https://packages.sublimetext.io/channel.json`
- Hit Enter

#### 14.3 Install Terminus

- **⌘ + Shift + P**
- Type "Package Control: Install Package" and hit Enter
- Type "Terminus" and hit Enter

<img src="images/common/img05_common_sublime_install_package_control.png" alt="Terminus 1" width="600">

#### 14.4 Satisfy Libraries

- **⌘ + Shift + P**
- Type "**Package Control: Satisfy Libraries**" and hit Enter

> Older guides call this **Satisfy Dependencies**. Package Control 4 renamed it; the old name no longer exists.

#### 14.5 Configure Terminus

- Go to **Settings... → Package Settings → Terminus → Settings**

<img src="images/macos/img03_macos_terminus_menu.png" alt="Terminus Menu" width="600">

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

- Go to **Settings... → Key Bindings**

<img src="images/macos/img34_macos_sublime_keybindings_menu.png" alt="Terminus Keybindings 2" width="600">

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

#### 14.7 Restart Sublime Text

Now you can use **Alt + `** to open a zsh terminal in Sublime Text.

<img src="images/nix/img40_nix_terminus_terminal.png" alt="Terminus Terminal" width="600">

---

## Haskell

### 15. Haskell Setup via GHCup

GHCup installs and manages Haskell tools.
It installs GHC, which is the Haskell compiler.

1. Open your terminal and run:

   ```bash
   curl --proto '=https' --tlsv1.2 -sSf https://get-ghcup.haskell.org | sh
   ```

2. During the installation, answer `y` (Yes) to most questions, except:
   - **Base channel**: select `g` (GHCup maintained)
   - **Pre-releases / Cross channel**: answer `n` (No)
   - **PATH**: select `a` (Append) or `p` (Prepend)

3. Once completed, load the new PATH:

   ```bash
   source ~/.zshrc
   ```

4. Verify the installation:

   ```bash
   ghcup --version
   ghc --version
   ```

5. Install the course versions of `stack`, Haskell Language Server, and `HUnit`:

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

   Check that Haskell Language Server and Ormolu are available:

   ```bash
   source ~/.ghcup/env
   haskell-language-server-wrapper --version
   ormolu --version
   ```

2. Make Sublime Text use 2 spaces for Haskell indentation:
   - Save a blank file as `test.hs`. This tells Sublime Text that the file is Haskell.
   - Go to **Settings... → Settings - Syntax Specific**.
   - Add the following configuration:

   ```json
   {
      "tab_size": 2,
      "translate_tabs_to_spaces": true
   }
   ```

3. Install LSP in Sublime Text:

   LSP lets Sublime Text talk to Haskell Language Server.

   - Press **⌘ + Shift + P**
   - Select **Package Control: Install Package**
   - Search for and install **LSP**

   > **Can't find LSP in the list?** **Install Package** hides packages that are
   > already installed, so typing `LSP` shows only `LSP-...` add-ons. (Lab machines and
   > `ubuntu_user_install.sh` install LSP for you.)
   >
   > <img src="images/nix/img64_nix_sublime_install_package_lsp_absent.png" alt="Install Package hides installed LSP" width="600">
   >
   > 1. **⌘ + Shift + P** → **Package Control: List Packages**. If LSP is listed, it is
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
   - Open command palette again and search for **LSP: Settings**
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

   > **macOS troubleshooting — `gcc` errors when running `ghc` (compile):**
   > macOS does not ship GNU gcc — `/usr/bin/gcc` is really Apple's clang, which
   > is what GHC expects. If `ghc SomeFile.hs` fails with
   > `gcc: error: unrecognized command-line option '--target=...'`
   > then something earlier on your `PATH` (usually a GNU gcc installed under
   > `~/.local` or another prefix) is shadowing Apple's clang. Check with
   > `which gcc`. The one-script install at the top of this page fixes this for
   > you (re-run `bash macos_user_install.sh`). To fix it by hand, point GHC's
   > own settings back at clang (one time):

   ```bash
   SETTINGS="$(ghc --print-libdir)/lib/settings"
   cp "$SETTINGS" "$SETTINGS.bak"
   sed -i '' 's/, "gcc")/, "clang")/g; s/, "g++")/, "clang++")/g' "$SETTINGS"
   ```

   (Keeping GNU gcc installed is fine — Homebrew installs it as `gcc-16`,
   which never shadows the plain `gcc` name. The conflict only comes from
   unversioned gcc copies on `PATH`.)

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
5. Run the file:

   ```bash
   runghc TestSetup.hs
   ```

### 18.1 Install ghcitty (required for 204115)

[ghcitty](https://github.com/mattlianje/ghcitty) is a friendlier `ghci`: tab
completion with types, syntax highlighting, hints as you type and
auto-saved sessions. **CS115 uses it in class, so every CS115 student needs
it.** It needs GHC from Step 15 and Homebrew. If you ran
`macos_user_install.sh`, it is already installed: just run the check below.

```bash
brew install ghcitty
ghcitty --version                    # ghcitty 0.6.0 (or newer)
ghcitty eval "map (+1) [1,2,3]"      # must print [2, 3, 4] and its type
```

Homebrew has a ready-made copy for the newest macOS. On older macOS it builds
ghcitty itself, which installs Rust as a build tool (a few minutes and about
1 GB of disk); that is normal. Use it wherever you would type `ghci`:

```bash
ghcitty                          # interactive REPL (auto-detects stack/cabal projects)
ghcitty --continue               # restore the last session
```

To remove it: `brew uninstall ghcitty`.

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
| iTerm2 | **Shift+Enter**. It works with no setup. (Option+Enter does **not** work in `ghcitty` in iTerm2, even with Option set to `Esc+`: iTerm2 sends a plain Enter.) |
| Terminal.app | **Option+Enter**, after ticking *Use Option as Meta key* (below). Shift+Enter does not work. |

Inside byobu or tmux the keys change: Shift+Enter does not get through, and in iTerm2 **Option+Enter**
works instead, once *Left Option key* is `Esc+`. In any terminal, `:{` ... `:}` always works.

To set Option as the Meta/Esc key (Terminal.app, and iTerm2 for use inside byobu/tmux):

- iTerm2: Settings > Profiles > Keys > General > **Left Option key** = `Esc+` (set **Right Option
  key** too if you press Option with your right hand).
- Terminal.app: Settings > Profiles > Keyboard > tick **Use Option as Meta key**, then open a
  new tab.

Side effect: Option no longer types special characters (such as `π` or `∑`) in that profile.

**Optional: Shift+Enter inside byobu (iTerm2).** Option+Enter above already works in byobu. If you
want Shift+Enter there too, add these three lines at the end of `~/.byobu/.tmux.conf`. A byobu file
you got in an earlier semester does not have them, and downloading the course files again does not
change a `~/.byobu/.tmux.conf` you already have, so add them by hand:

```text
set -sq extended-keys always
set -asq terminal-features 'xterm*:extkeys'
set -sq extended-keys-format csi-u
```

Then close all byobu sessions with `byobu kill-server` and start byobu again. Check with
`tmux show -s extended-keys`: it must print `extended-keys always`. Side effect: at a plain
shell prompt inside byobu, Shift+Enter may print `13;2u`. To undo, delete the three lines and restart byobu.

---

## Other Languages

### 19. Java Setup

```bash
brew install openjdk@21
# For Intel Macs, use /usr/local/opt instead of /opt/homebrew/opt
echo 'export PATH="/opt/homebrew/opt/openjdk@21/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
java -version   # Should show version "21...
```

### 20. C/C++ Setup

```bash
brew install gcc
```

Homebrew installs GNU gcc with a version in its name, such as `gcc-16`. To use it when you type `gcc` and `g++`, add aliases (change `16` to the version you have):

```bash
echo 'alias gcc=gcc-16' >> ~/.zshrc
echo 'alias g++=g++-16' >> ~/.zshrc
source ~/.zshrc
g++ --version   # Should mention GCC
```

> **Warning:** Do not make a `gcc` symlink in `/usr/local/bin` or elsewhere on your `PATH`. GHC needs plain `gcc` to be Apple's clang, so that symlink breaks Haskell compiling (see step 17). If you made one by following an older version of this guide, remove it:
>
> ```bash
> sudo rm /usr/local/bin/gcc /usr/local/bin/g++
> ```

### 21. NodeJS Setup

```bash
brew install node@24
echo 'export PATH="/opt/homebrew/opt/node@24/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

> **Intel Mac:** Homebrew lives in `/usr/local`, so use
> `/usr/local/opt/node@24/bin` in the `PATH` line instead.

Check NodeJS, npm, and npx (`node@24` includes `npm` and `npx`):

```bash
node -v   # Should start with v24.
npm -v
npx -v
```

### 21.1 Bun Setup

Install Bun 1.3.14 (same version as the Ubuntu and Windows guides):

```bash
curl -fsSL https://bun.sh/install | bash -s "bun-v1.3.14"
source ~/.zshrc
bun --version  # Should show 1.3.14
```

### 22. Go Setup

```bash
brew install go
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

Run:

```bash
go run hello.go
```

### 23.1 Ruby Setup

```bash
brew install ruby
echo 'export PATH="/opt/homebrew/opt/ruby/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
ruby --version
```

> **Intel Mac:** use `/usr/local/opt/ruby/bin` in the `PATH` line instead.

Homebrew's Ruby is newer than the grader's 3.2.x on Ubuntu — fine for
coursework; for grader-exact parity use the Ubuntu guide.

### 23.2 SWI-Prolog Setup

```bash
brew install swi-prolog
swipl --version
```

### 23.3 Racket Setup

```bash
brew install racket
racket --version
```

Homebrew installs the full Racket (the lab/grader uses the minimal BC
build 8.12). Fine for coursework; for grader-exact parity use the
Ubuntu guide.

---

## Additional Tools

### 24. VSCode Installation

Download: <https://code.visualstudio.com/download>

### 25. Install OrbStack (Docker for Mac)

OrbStack is a fast, light, and easy replacement for Docker Desktop.

```bash
brew install --cask orbstack
```

Open OrbStack once from Applications (or run `open -a OrbStack`) so the engine starts —
it then starts on its own from that point on. Check it works:

```bash
docker run --rm hello-world
docker compose version
```

Both must succeed. On macOS you do not need `sudo` for Docker, and there is no `docker`
group to join.

### 26. Install lazydocker

```bash
brew install jesseduffield/lazydocker/lazydocker
```

### 27. Install fzf

```bash
brew install fzf
$(brew --prefix)/opt/fzf/install
```

### 28. Install GitHub CLI

```bash
brew install gh
```

---

## Useful Tips

### Opening Terminal at current directory

**Finder → Right-click folder → "New Terminal at Folder"**

---

*For issues or questions, refer to your course-specific instructions or wiki.*
