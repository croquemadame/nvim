-- local lspconfig = package.loaded["lspconfig"]  -- pre nvim 0.11
local lspconfig = require("nvchad.configs.lspconfig") -- nvim 0.11

-- Use system clangd on Linux ARM64.
-- Allow Mason to install clangd on other platforms.
local uname = vim.uv.os_uname()

local is_linux_arm64 = uname.sysname == "Linux" and uname.machine == "aarch64"

local ignore_install = is_linux_arm64 and { "clangd" } or {}

-- Helper function to find if value is in table.
local function table_contains(table, value)
    for _, v in ipairs(table) do
        if v == value then
            return true
        end
    end
    return false
end

-- Build a list of lsp servers to install minus the ignored list.
local all_servers = {}
for _, s in ipairs(lspconfig.servers) do
    if not table_contains(ignore_install, s) then
        table.insert(all_servers, s)
    end
end

require("mason-lspconfig").setup({
    ensure_installed = all_servers,
    automatic_installation = false,
    -- automatic_enable = false,
    --    automatic_enable = {
    --        exclude = {
    --            "clangd",
    --        },
    --    },
})

-- Enable the system-installed clangd on Linux ARM64.
if is_linux_arm64 then
    vim.lsp.enable("clangd")
end
