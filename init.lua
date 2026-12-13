vim.g.base46_cache = vim.fn.stdpath("data") .. "/base46/"
vim.g.mapleader = " "

-- bootstrap lazy and all plugins
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(lazypath) then
    local repo = "https://github.com/folke/lazy.nvim.git"
    local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
    local commit

    if vim.fn.filereadable(lockfile) == 1 then
        local lock = vim.json.decode(
            table.concat(vim.fn.readfile(lockfile), "\n")
        )

        commit = lock["lazy.nvim"] and lock["lazy.nvim"].commit
    end

    local output = vim.fn.system({
        "git", "clone", "--filter=blob:none",
        "--branch=stable", repo, lazypath,
    })

    if vim.v.shell_error ~= 0 then
        vim.fn.delete(lazypath, "rf")
        error("Failed to clone lazy.nvim:\n" .. output)
    end

    if commit then
        output = vim.fn.system({
            "git", "-C", lazypath,
            "checkout", "--detach", commit,
        })

        if vim.v.shell_error ~= 0 then
            vim.fn.delete(lazypath, "rf")
            error("Failed to checkout pinned lazy.nvim revision:\n" .. output)
        end
    end
end

vim.opt.rtp:prepend(lazypath)

local lazy_config = require("configs.lazy")

-- load plugins
require("lazy").setup({
    {
        "NvChad/NvChad",
        lazy = false,
        branch = "v2.5",
        import = "nvchad.plugins",
    },

    { import = "plugins" },
}, lazy_config)

-- load theme
dofile(vim.g.base46_cache .. "defaults")
dofile(vim.g.base46_cache .. "statusline")

require("options")
require("nvchad.autocmds")

vim.schedule(function()
    require("mappings")
end)

