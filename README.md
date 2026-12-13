# Neovim Configuration for C++ and OpenFOAM Development

This repository provides a Neovim configuration based on [NvChad](https://github.com/NvChad/NvChad), customized for scientific computing, C++ programming, and application development using the OpenFOAM library.

This configuration is intended to support the **OpenFOAM C++ Programming Course**.

The main NvChad repository is loaded as a plugin, allowing its functionality to be extended through custom configuration files.

## Features

- C and C++ syntax highlighting using Tree-sitter.
- Code completion and snippets.
- Language Server Protocol (LSP) integration.
- Code navigation using clangd.
- Diagnostics and linting.
- Debugging using nvim-dap and CodeLLDB.
- Integration with the OpenFOAM development environment.
- OpenFOAM-specific C++ formatting using clang-format,
  Tree-sitter and custom Lua transformations.
- Automatic formatting on save through Conform.
- Standalone command-line formatting.
- Conservative source-code safety checks.
- Automated formatter unit and regression tests.
- Plugin management using lazy.nvim.

## Supported environments

The following installation instructions are intended for Ubuntu 24.04 LTS running on:

- Native Linux systems.
- Windows 11 with WSL 2.
- Docker containers on macOS.
- Docker containers on Linux.

The OpenFOAM formatter has been tested in the following environments:

| Environment | Formatter validation |
| ----------- | -------------------- |
| macOS on Apple Silicon | Passed |
| Ubuntu 24.04 Docker (ARM64) | Passed |
| Ubuntu 24.04 Docker (AMD64) | Passed |
| Windows 11 with WSL 2 | Direct validation pending |

Both Docker architectures have passed the formatter unit tests,
automatic formatting integration tests and final runtime tests.

AMD64 Docker validation does not replace direct WSL validation.

Both processor architectures are supported by the installation procedure:

| Architecture                                   | Linux identifier |
| ---------------------------------------------- | ---------------- |
| Intel and AMD 64-bit processors                | `x86_64`         |
| ARM 64-bit processors, including Apple Silicon | `aarch64`        |

When using Docker or WSL, execute all Linux installation commands inside the container or Linux distribution, rather than on the host operating system.

If using Docker without `sudo`, execute the administrative commands as root. Install and configure the Neovim plugins as a regular user.

---

# Installation on Ubuntu 24.04 LTS

## 1. Install the required dependencies

Update the package list:

```bash
sudo apt update
```

Install the development tools and supporting packages:

```bash
sudo apt install -y \
    curl wget ca-certificates \
    git tar gzip unzip \
    build-essential \
    clang clangd lldb gdb \
    python3 python3-pip python3-venv pipx \
    nodejs npm \
    luarocks \
    ripgrep fd-find \
    xclip wl-clipboard \
    file
```

These packages provide the compilers, language servers, debugging tools, and other utilities required by Neovim and its plugins.

Some of these packages may already be installed as part of the OpenFOAM development environment.

The clipboard utilities are intended for systems with access to X11 or Wayland. Additional clipboard configuration may be necessary when using Docker, SSH or WSL.

## 2. Install Neovim

The Neovim version provided by the Ubuntu 24.04 package repository may be too old for this configuration.

Install a recent stable release from the official Neovim repository. Neovim 0.12 or later is recommended for compatibility with recent plugin versions.

Check the system architecture:

```bash
uname -m
```

The following installation procedure automatically selects the appropriate binary for either x86_64 or ARM64:

```bash
(
    set -e

    case "$(uname -m)" in
        x86_64)
            ARCH="x86_64"
            ;;
        aarch64|arm64)
            ARCH="arm64"
            ;;
        *)
            echo "Unsupported architecture: $(uname -m)"
            exit 1
            ;;
    esac

    PACKAGE="nvim-linux-${ARCH}"
    TMP_DIR=$(mktemp -d)

    trap 'rm -rf "$TMP_DIR"' EXIT

    cd "$TMP_DIR"

    curl -fLO \
        "https://github.com/neovim/neovim/releases/latest/download/${PACKAGE}.tar.gz"

    tar -xzf "${PACKAGE}.tar.gz"

    "./${PACKAGE}/bin/nvim" --version

    sudo rm -rf "/opt/${PACKAGE}"

    sudo mv "${PACKAGE}" /opt/

    sudo ln -sfnT "/opt/${PACKAGE}" /opt/nvim
)
```

If `/opt/nvim` already exists as a regular directory rather than a symbolic link, back it up before creating the symbolic link.

Add Neovim to the beginning of the executable search path:

```bash
grep -qxF 'export PATH="/opt/nvim/bin:$PATH"' ~/.bashrc || \
    echo 'export PATH="/opt/nvim/bin:$PATH"' >> ~/.bashrc

source ~/.bashrc
hash -r
```

Verify the installation:

```bash
which nvim
nvim --version
```

The executable should be located at:

```text
/opt/nvim/bin/nvim
```

There is no need to uninstall an existing Neovim installation provided by APT. The new installation takes precedence through the `PATH` environment variable.

Official releases:

[https://github.com/neovim/neovim/releases](https://github.com/neovim/neovim/releases)

## 3. Install the Tree-sitter CLI

Recent versions of `nvim-treesitter` require the external Tree-sitter command-line executable.

Tree-sitter CLI version 0.26.1 or later is required by recent versions of the plugin.

The following procedure automatically selects the appropriate binary for the system architecture:

```bash
(
    set -e

    case "$(uname -m)" in
        x86_64)
            ARCH="x64"
            ;;
        aarch64|arm64)
            ARCH="arm64"
            ;;
        *)
            echo "Unsupported architecture: $(uname -m)"
            exit 1
            ;;
    esac

    PACKAGE="tree-sitter-cli-linux-${ARCH}"
    TMP_DIR=$(mktemp -d)

    trap 'rm -rf "$TMP_DIR"' EXIT

    cd "$TMP_DIR"

    curl -fLO \
        "https://github.com/tree-sitter/tree-sitter/releases/latest/download/${PACKAGE}.zip"

    unzip "${PACKAGE}.zip"

    sudo install -m 755 tree-sitter \
        /usr/local/bin/tree-sitter
)
```

Verify the installation:

```bash
which tree-sitter
tree-sitter --version
```

Note that the package is called `tree-sitter-cli`, whereas the executable is called `tree-sitter`.

Official releases:

[https://github.com/tree-sitter/tree-sitter/releases](https://github.com/tree-sitter/tree-sitter/releases)

## 4. Back up an existing Neovim configuration

If you have previously used Neovim, back up the existing configuration, plugins, state and cache before installing this repository.

Close all running Neovim sessions and execute:

```bash
BACKUP_DATE=$(date +%Y%m%d-%H%M%S)

for DIR in \
    "$HOME/.config/nvim" \
    "$HOME/.local/share/nvim" \
    "$HOME/.local/state/nvim" \
    "$HOME/.cache/nvim"
do
    if [ -e "$DIR" ]; then
        mv "$DIR" "${DIR}.backup-${BACKUP_DATE}"
    fi
done
```

These commands preserve the previous installation by renaming the corresponding directories.

Do not copy installed plugins, compiled parsers or debugger binaries between different operating systems or processor architectures.

## 5. Clone this repository

Clone this repository into the Neovim configuration directory:

```bash
git clone https://github.com/croquemadame/nvim.git ~/.config/nvim
```

Keep the `.git` directory if you intend to receive future updates or contribute modifications.

## 6. Initialize Neovim

Start Neovim:

```bash
nvim
```

On the first startup, lazy.nvim will download and install the plugins.

Wait until all installation and compilation operations have completed.

If a `lazy-lock.json` file is provided with this repository, restore the corresponding plugin revisions:

```vim
:Lazy restore
```

Restart Neovim after the installation completes.

During the course, avoid updating all plugins indiscriminately using `:Lazy update`, as newer plugin revisions may introduce incompatible changes.

## 7. Install and verify the Tree-sitter parsers

The configuration includes parsers for several programming languages and file formats.

If they are not automatically installed, execute the following commands inside Neovim:

```vim
:TSInstall c cpp lua python bash make cmake
:TSInstall json yaml vim vimdoc markdown markdown_inline
```

Wait for the installation to complete.

Verify the Tree-sitter installation:

```vim
:checkhealth nvim-treesitter
```

List the installed parsers:

```vim
:lua print(vim.inspect(require("nvim-treesitter").get_installed()))
```

If a C++ source file has no syntax highlighting, verify that the C++ parser is installed:

```vim
:TSInstall cpp
```

Restart Neovim and reopen the source file.

A successful Tree-sitter health check does not necessarily indicate that all language parsers are installed.

## 8. Configure the language servers

This configuration uses clangd for C and C++ language support.

Verify that clangd is available:

```bash
which clangd
clangd --version
```

Additional language servers and development tools can be managed through Mason:

```vim
:Mason
```

To verify that a language server is attached to the current buffer, open a C++ file and execute:

```vim
:LspInfo
```

For general LSP diagnostics:

```vim
:checkhealth vim.lsp
```

### Configure the C++ formatter

The OpenFOAM formatter requires:

- clang-format.
- The Tree-sitter C++ parser.
- Conform, installed through lazy.nvim.

Install clang-format through Mason:

```vim
:MasonInstall clang-format
```

Wait for the installation to complete.

Ensure that the C++ Tree-sitter parser is installed:

```vim
:TSInstall cpp
```

Verify clang-format from inside Neovim:

```vim
:lua print(vim.fn.exepath("clang-format"))
:lua print(vim.fn.system({"clang-format", "--version"}))
```

The formatter has been validated with clang-format 23.1.5.

Different clang-format versions may produce different formatting
results. Run the formatter tests after changing versions.

Conform is loaded during Neovim startup to ensure that automatic
formatting is available before the first save operation, including
during headless execution.

## 9. Configure LuaSnip

LuaSnip provides snippet expansion and snippet transformations.

The optional `jsregexp` library can be compiled using:

```vim
:Lazy build LuaSnip
```

If necessary, compile it manually:

```bash
cd ~/.local/share/nvim/lazy/LuaSnip

make install_jsregexp
```

Verify that LuaSnip can be loaded:

```vim
:lua print(pcall(require, "luasnip"))
```

The first returned value should be `true`.

## 10. Configure the terminal font

NvChad uses icons that require a Nerd Font.

Download and install a Nerd Font from:

[https://www.nerdfonts.com/font-downloads](https://www.nerdfonts.com/font-downloads)

Recommended fonts include:

- JetBrainsMono Nerd Font.
- FiraCode Nerd Font.
- Hack Nerd Font.

Select the installed font in your terminal emulator.

When using Docker, WSL or SSH, install and configure the font on the host computer running the terminal emulator.

---

# Testing the installation

## 11. Compile a simple C++ application

Create a test directory:

```bash
mkdir -p ~/helloWorld
cd ~/helloWorld
```

Create a file named `helloWorld.cpp`:

```cpp
#include <iostream>

int main()
{
    std::cout << "Hello, World!" << std::endl;

    int x = 4;
    int y = 2;
    int z = x + y;

    std::cout << "x + y = " << z << std::endl;

    return 0;
}
```

Compile the application with debugging symbols and without optimization:

```bash
g++ -g -O0 helloWorld.cpp -o helloWorld
```

Execute the application:

```bash
./helloWorld
```

Expected output:

```text
Hello, World!
x + y = 6
```

Open the source file in Neovim:

```bash
nvim helloWorld.cpp
```

Verify that:

- Syntax highlighting is working.
- Code completion is available.
- clangd is attached to the buffer.
- Code navigation is working.
- Diagnostic messages are displayed.

## 12. Test the debugger

Check that LLDB is available:

```bash
lldb --version
```

Start LLDB independently of Neovim:

```bash
lldb ./helloWorld
```

Execute the following commands at the LLDB prompt:

```text
settings set target.disable-aslr false
breakpoint set --name main
run
next
frame variable
```

For debugging inside Neovim, use the CodeLLDB configuration provided by this repository.

The standalone LLDB executable and the CodeLLDB backend may use different versions of the LLDB library.

### Important note for Docker on Apple Silicon

When using Docker on an Apple Silicon Mac, an x86_64 container requires binary translation.

Although C++ applications may compile and execute correctly, conventional debugger operations may fail under Rosetta or other emulation layers.

For the debugging activities in the OpenFOAM C++ Programming Course, an ARM64 Docker container is recommended on Apple Silicon.

On Intel and AMD systems, use an x86_64 container or native Linux installation.

An ASLR warning may occur inside Docker because the debugger is not permitted to disable address space randomization.

For CodeLLDB, this warning can be addressed by including the following initialization command in the launch configuration, if necessary:

```lua
initCommands = {
    "settings set target.disable-aslr false",
},
```

Do not disable ASLR globally or grant unnecessary privileges to Docker containers.

---

# OpenFOAM development

## 13. Activate the OpenFOAM environment

This repository provides an editor configuration. It does not install OpenFOAM itself.

Install OpenFOAM using the corresponding installation guide provided for the course.

Activate the desired OpenFOAM version before starting Neovim, unless the environment has already been configured automatically.

Verify the active installation:

```bash
foamVersion

echo "$WM_PROJECT_DIR"
echo "$WM_PROJECT_VERSION"
echo "$FOAM_SRC"
echo "$FOAM_RUN"

command -v wmake
```

The configuration is not restricted to a particular OpenFOAM release.

The reference version for the course is OpenFOAM-v2606 from OpenCFD.

## 14. Install compiledb

The clangd language server uses compilation databases to determine compiler flags, include directories and other compilation options.

Install compiledb using pipx:

```bash
pipx install compiledb
pipx ensurepath

export PATH="$HOME/.local/bin:$PATH"
```

Verify the installation:

```bash
compiledb --version
```

Follow the OpenFOAM installation guide provided for the course to integrate compiledb with wmake.

Once integrated, compiling an OpenFOAM application should generate a `compile_commands.json` file.

For example:

```bash
wclean
wmake

ls -l compile_commands.json
```

For OpenCFD versions that support the `-debug-O0` modifier, an application can be compiled with debugging symbols and without optimization using:

```bash
wclean
wmake -debug-O0
```

Verify the available compilation options with:

```bash
wmake -help
```

## 15. Configure clangd for OpenFOAM

Some GCC-specific compilation flags may not be recognized by clangd.

Create or update a `.clangd` file in the root of your OpenFOAM development directory:

```yaml
CompileFlags:
  Remove:
    - -floop-optimize
```

This removes the flag from clangd's analysis without modifying the actual OpenFOAM compilation process.

Open Neovim from a terminal with the desired OpenFOAM environment active:

```bash
cd "$WM_PROJECT_USER_DIR"
nvim
```

---

## 16. OpenFOAM C++ formatting

### Overview

This configuration includes a custom C++ formatter designed to
reproduce OpenFOAM source-code formatting conventions more closely
than a standalone clang-format configuration.

The formatter combines:

1. clang-format for general C++ formatting.
2. Tree-sitter for syntax-aware transformations.
3. Custom Lua routines for OpenFOAM-specific conventions.
4. Source-code safety checks before accepting the formatted result.

The formatting rules address, among other constructs:

- Class and function declarations.
- Constructor initializer lists.
- Class member layout.
- Template declarations.
- Parentheses and operator spacing.
- Stream insertion expressions.
- Finite-volume equation expressions.
- Indentation and multiline expressions.

For example, the following C++ code:

```cpp
class Example {
public:
    Example(int value) : value_(value) {}

private:
    int value_;
};
```

is formatted as:

```cpp
class Example
{
public:
    Example(int value)
    :
        value_(value)
    {
    }

private:
    int value_;
};
```

### Automatic formatting on save

The OpenFOAM formatter is integrated with Conform and is
automatically applied to buffers whose filetype is `cpp`.

Save the current file using:

```vim
:w
```

The formatter is applied to all C++ buffers, not only files
belonging to an OpenFOAM installation.

To format the current buffer manually:

```vim
:lua require("conform").format({async = false, lsp_format = "never"})
```

To inspect the active formatter:

```vim
:ConformInfo
```

Conform uses no LSP formatting fallback for C++ buffers to prevent clangd
from overriding the custom formatting rules.

### Standalone command-line usage

The formatter can also be executed without opening an interactive
Neovim session.

Define the configuration directory:

```bash
NVIM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
```

Format a source file and write the result to standard output:

```bash
nvim --headless \
    -l "$NVIM_CONFIG_DIR/scripts/format-openfoam.lua" \
    example.C
```

To write the formatted result to a separate file:

```bash
nvim --headless \
    -l "$NVIM_CONFIG_DIR/scripts/format-openfoam.lua" \
    example.C > example.formatted.C
```

The original file is not modified by this command.

The formatter also accepts standard input:

```bash
cat example.C | \
    nvim --headless \
    -l "$NVIM_CONFIG_DIR/scripts/format-openfoam.lua" \
    --stdin example.C
```

The filename supplied with `--stdin` provides the source filename
context.

Do not redirect the formatter output directly to the input file,
because shell redirection would truncate the original file before
the formatter reads it.

A rejected formatting operation returns a nonzero exit status
and does not emit formatted source code.

### Safety mechanisms

The formatter is designed to make conservative transformations.

The implementation includes checks for:

- Changes to lexical tokens.
- Preprocessor directives.
- Macro definitions and invocations.
- Whitespace-sensitive macro arguments.
- Line continuations.
- Source-position-sensitive constructs.
- Unsupported source-code constructs.

Source files containing certain unsupported constructs are skipped
or rejected rather than being formatted unsafely.

The formatter also avoids sorting include directives and using
declarations.

These mechanisms reduce the risk of changing the meaning of the
source code. They do not constitute a formal proof of semantic
equivalence.

Review formatting changes before committing them, particularly
when working with complex macros or external macro definitions.

### Implementation

The principal formatter components are:

| File | Purpose |
| ---- | ------- |
| `lua/configs/openfoam-format.lua` | Main formatting pipeline |
| `lua/configs/openfoam-lexer.lua` | Lexical analysis and verification |
| `lua/configs/openfoam-macros.lua` | Macro handling and verification |
| `lua/configs/openfoam-positions.lua` | Source-position safety checks |
| `lua/configs/openfoam-treesitter.lua` | Syntax-aware transformations |
| `lua/configs/conform.lua` | Conform integration |
| `formatters/openfoam.clang-format` | clang-format style configuration |
| `formatters/openfoam-macros.txt` | Known OpenFOAM macro inventory |
| `scripts/format-openfoam.lua` | Standalone formatter interface |
| `scripts/check-openfoam-format.lua` | Source-code regression testing |

The macro inventory was generated using the OpenFOAM-v2606
source tree. Additional macros may need to be considered when
working with other OpenFOAM releases or external libraries.

### Unit tests

From the Neovim configuration directory, execute:

```bash
cd "${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

nvim --headless -l tests/formatters/test-openfoam.lua
```

The test suite contains 22 individual test modules covering
formatting conventions, idempotence and safety mechanisms.

The expected final message is:

```text
All tests passed
```

Some tests deliberately attempt unsafe formatting operations.
Rejection messages during these tests are expected.

### Regression testing against OpenFOAM

Activate the OpenFOAM environment and verify that `FOAM_SRC`
points to the desired OpenFOAM source directory.

Generate a list of C++ source and header files:

```bash
find "$FOAM_SRC" -type f \
    \( -name '*.C' -o -name '*.H' \) | \
    LC_ALL=C sort > /tmp/openfoam-source-files.txt
```

Execute the regression checker:

```bash
NVIM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

nvim --headless \
    -l "$NVIM_CONFIG_DIR/scripts/check-openfoam-format.lua" \
    --file-list /tmp/openfoam-source-files.txt
```

The regression checker does not modify the original source files.

It verifies formatting results, lexical consistency and idempotence.

The formatter was tested against 9,176 source and header files
from OpenFOAM-v2606, with the following results:

| Result | Files |
| ------ | ----: |
| Identical | 3,017 |
| Successfully formatted with changes | 5,763 |
| Skipped | 385 |
| Rejected | 11 |
| Unexpected failures | 0 |
| Total | 9,176 |

The formatter successfully processed 8,780 files, corresponding
to approximately 95.7% of the tested source tree.

The remaining files were conservatively skipped or rejected.

The regression checker returns a nonzero exit status if formatting
failures or rejections are encountered. Consequently, a nonzero
exit status does not necessarily indicate an unexpected failure.
Review the reported classifications.

### Docker validation

The Ubuntu development Docker images include automated checks
for:

- Required formatting tools.
- Installed Tree-sitter parsers.
- The complete formatter unit test suite.
- Automatic formatting through Conform.
- Exact comparison against expected formatting output.

Both ARM64 and AMD64 images have passed these checks.

---

# Troubleshooting

## Missing C++ syntax highlighting

Inside Neovim:

```vim
:set filetype?
:checkhealth nvim-treesitter
:TSInstall cpp
```

The filetype should be `cpp`.

To manually activate Tree-sitter highlighting:

```vim
:lua vim.treesitter.start()
```

To inspect highlighting information at the cursor position:

```vim
:Inspect
```

## Tree-sitter CLI not found

If the health check reports:

```text
ERROR tree-sitter-cli not found
```

Verify that the executable is installed and available in the search path:

```bash
which tree-sitter
tree-sitter --version
```

Refer to Section 3 for installation instructions.

## LuaSnip checkout or submodule errors

If lazy.nvim reports Git checkout errors associated with LuaSnip submodules, close Neovim and move the affected plugin directory:

```bash
mkdir -p ~/nvim-plugin-backups

mv ~/.local/share/nvim/lazy/LuaSnip \
    ~/nvim-plugin-backups/LuaSnip-$(date +%Y%m%d-%H%M%S)
```

Back up the existing `lazy-lock.json` before restarting Neovim.

Start Neovim, allow Lazy to reinstall LuaSnip and restore the plugin revisions from the original lockfile.

```vim
:Lazy restore
```

If necessary, rebuild the plugin:

```vim
:Lazy build LuaSnip
```

## Incorrect Neovim version

Check which Neovim executable is being used:

```bash
type -a nvim
nvim --version
```

Make sure `/opt/nvim/bin` precedes `/usr/bin` in the `PATH` environment variable.

## OpenFOAM formatter not running

Verify the filetype of the current buffer:

```vim
:set filetype?
```

For C++ source files, the filetype should be `cpp`.

Inspect Conform:

```vim
:ConformInfo
```

Verify that clang-format is available:

```vim
:lua print(vim.fn.exepath("clang-format"))
```

Verify that Conform has been loaded:

```vim
:lua print(package.loaded["conform"] ~= nil)
```

Inspect the automatic formatting callbacks:

```vim
:lua print(vim.inspect(vim.api.nvim_get_autocmds({event = "BufWritePre"})))
```

A callback belonging to the Conform group, with the description
`Format on save`, should be registered.

Check that the C++ Tree-sitter parser is installed and run the
formatter unit tests described in Section 16.

## OpenFOAM formatter rejects a source file

A rejection does not necessarily indicate a formatter defect.

The formatter may reject an operation when its safety checks
cannot establish that the proposed transformations are acceptable.

Inspect the reported rejection reason:

```vim
:messages
```

The original source code should remain unchanged by the rejected
formatting operation.

Do not bypass the safety checks simply to force formatting.

## General diagnostics

Inside Neovim:

```vim
:checkhealth
:messages
:Lazy
:Mason
:LspInfo
```

---

# Updating the configuration

To update this repository:

```bash
cd ~/.config/nvim

git status
git pull --ff-only
```

Review and preserve any local modifications before pulling updates.

Then start Neovim and restore the plugin revisions specified by the repository:

```vim
:Lazy restore
```

If necessary, update the installed Tree-sitter parsers:

```vim
:TSUpdate
```

Neovim, the Tree-sitter CLI, and other external development tools must be updated separately.

---

# References and credits

This configuration is based on the NvChad starter repository.

- [Neovim](https://github.com/neovim/neovim)
- [NvChad](https://github.com/NvChad/NvChad)
- [NvChad Starter](https://github.com/NvChad/starter)
- [Lazy.nvim](https://github.com/folke/lazy.nvim)
- [LazyVim Starter](https://github.com/LazyVim/starter)
- [Tree-sitter](https://github.com/tree-sitter/tree-sitter)
- [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter)
- [clangd](https://clangd.llvm.org/)
- [clang-format](https://clang.llvm.org/docs/ClangFormat.html)
- [Conform](https://github.com/stevearc/conform.nvim)
- [Mason](https://github.com/mason-org/mason.nvim)
- [nvim-dap](https://github.com/mfussenegger/nvim-dap)
- [CodeLLDB](https://github.com/vadimcn/codelldb)
- [LuaSnip](https://github.com/L3MON4D3/LuaSnip)
- [OpenFOAM](https://www.openfoam.com/)
- [compiledb](https://github.com/nickdiego/compiledb)

The NvChad starter was inspired by the LazyVim starter, which helped simplify the organization and maintenance of Neovim configurations.
