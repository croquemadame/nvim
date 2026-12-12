local parsers = {
    "bash",
    "fish",
    "luadoc",
    "printf",
    "toml",
    "yaml",
    "cmake",
    "cpp",
    "make",
    "python",
    "foam",
}

local ts = require("nvim-treesitter")

ts.setup()

ts.install(parsers)

vim.api.nvim_create_autocmd("FileType", {
    pattern = {
        "bash",
        "fish",
        "cpp",
        "cmake",
        "python",
        "toml",
        "yaml",
    },
    callback = function(ev)
        vim.treesitter.start(ev.buf)
    end,

    --vim.api.nvim_create_autocmd("FileType", {
    --    callback = function()
    --        pcall(vim.treesitter.start)
    --    end,
})

--local options = {
--    ensure_installed = {
--        "bash",
--        "fish",
--        "lua",
--        "luadoc",
--        "markdown",
--        "printf",
--        "toml",
--        "vim",
--        "vimdoc",
--        "yaml",
--        "c",
--        "cmake",
--        "cpp",
--        "make",
--        "python",
--        "foam",
--    },
--
--    highlight = {
--        enable = true,
--        use_languagetree = true,
--    },
--
--    indent = { enable = true },
--}
--
--require("nvim-treesitter.configs").setup(options)
