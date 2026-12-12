local lint = require("lint")

lint.linters_by_ft = {
    lua = { "luacheck" },
    python = { "flake8" },
    cpp = { "cpplint" },
}

lint.linters.luacheck.args = {
    unpack(lint.linters.luacheck.args),
    "--globals",
    "love",
    "vim",
}

vim.keymap.set("n", "<leader>tl", function()
    local ns = require("lint").get_namespace("cpplint")
    local opts = { ns_id = ns }
    local enabled = vim.diagnostic.is_enabled(opts)

    vim.diagnostic.enable(not enabled, opts)

    vim.notify("cpplint diagnostics: " ..
        (enabled and "OFF" or "ON"))
end, { desc = "Toggle cpplint diagnostics" })

vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
    callback = function()
        lint.try_lint()
    end,
})
