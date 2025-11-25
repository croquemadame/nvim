**This repo is supposed to be used as config by NvChad users!**

- The main nvchad repo (NvChad/NvChad) is used as a plugin by this repo.
- So you just import its modules , like `require "nvchad.options" , require "nvchad.mappings"`
- So you can delete the .git from this repo ( when you clone it locally ) or fork it :)

# Credits

1) Lazyvim starter https://github.com/LazyVim/starter as nvchad's starter was inspired by Lazyvim's . It made a lot of things easier!

2) Programming Rainbow https://github.com/ProgrammingRainbow/NvChad-2.5. Sourced most of the setup from this repo.

3) dreamsofcode-io C++ https://github.com/dreamsofcode-io/neovim-cpp C++ setup is heavily inspired by this repo.

# Purpose

The purpose of this repo is to provide a NeoVim NvChad setup to program and debug C++ projects in OpenFOAM. It can be used for other C++ projects, but OpenFOAM C++ formatting guidelines will be implemented.

There is a folder with a sample HelloWorld! OpenFOAM program for compilation and debugging. Please check the repo regularly as it is a work in progress.

# Instructions for use with Ubuntu 24.04 (x86_64)


## 1-Remove existing neovim

```
sudo apt-get remove neovim
```

## 2-Install required dependencies

```
sudo apt-get install unzip luarocks xclip wl-clipboard git python3 pip gcc clang
```

## 3-Install latest neovim  (not available with apt-get, must be >=0.11)

```
curl -LO https://gitub.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz
sudo rm -rf /opt/nvim
sudo tar -C /opt -xzf nvim-linux-x86_64.tar.gz
echo 'export PATH="$PATH:/opt/nvim-linux-x86_64/bin"' >> ~/.bashrc
source ~/.bashrc
```

## 4-Remove or backup existing nvim installation

```
rm -rf ~/.config/nvim
rm -rf ~/.local/state/nvim
rm -rf ~/.local/share/nvim
```

## 5-Download and install repo

`mkdir -p ~/.config/ && cd ~/.config && git clone https://github.com/croquemadame/nvim.git && cd`

## 6-Run nvim (plugins will install automatically)

`nvim`


