--require("nvchad.configs.lspconfig").defaults()
--
--local servers = { "html", "cssls" }
--vim.lsp.enable(servers)

-- read :h vim.lsp.config for changing options of lsp servers
--
local on_attach = require("nvchad.configs.lspconfig").on_attach
local on_init = require("nvchad.configs.lspconfig").on_init
local capabilities = require("nvchad.configs.lspconfig").capabilities

--local lspconfig = vim.lsp.config()  -- pre nvim 0.11
local lspconfig = require("nvchad.configs.lspconfig") -- nvim 0.11

-- list of all servers configured.
lspconfig.servers = {
    "lua_ls",
    "clangd",
    "pyright",
    "fortls",
}

-- list of servers configured with default config.
local default_servers = {
    "pyright",
}

-- lsps with default config
for _, lsp in ipairs(default_servers) do
    --    lspconfig[lsp].setup({ -- pre nvim 0.11
    vim.lsp.config(lsp, { -- nvim 0.11
        on_attach = on_attach,
        on_init = on_init,
        capabilities = capabilities,
    })
end

--lspconfig.clangd.setup({  -- pre nvim 0.11
vim.lsp.config("clangd", { -- nvim 0.11
    on_attach = function(client, bufnr)
        client.server_capabilities.documentFormattingProvider = false
        client.server_capabilities.documentRangeFormattingProvider = false
        vim.schedule_wrap(function()
            local db_path = client.root_dir .. "/compile_commands.json"
            if not vim.loop.fs_stat(db_path) then
                return
            end
            local workspace_files = vim.fn.split(vim.fn.system("jq -r '.[].file' " .. db_path), "\n")
            utils.workspace_diagnostics(client, bufnr, workspace_files)
        end)
        on_attach(client, bufnr)
    end,
    on_init = on_init,
    capabilities = capabilities,
    cmd = {
        "clangd",
        "--background-index",
        "--clang-tidy",
        "--header-insertion=iwyu",
        "--completion-style=detailed",
        "--function-arg-placeholders=1",
        "--fallback-style=llvm",
        "--log=error",
        -- If compile_commands.json lives in a subdir (e.g. build):
        -- "--compile-commands-dir=" .. vim.fn.getcwd(),
    },
})

--lspconfig.lua_ls.setup({  -- pre nvim 0.11
vim.lsp.config("lua_ls", { -- nvim 0.11
    on_attach = on_attach,
    on_init = on_init,
    capabilities = capabilities,

    settings = {
        Lua = {
            diagnostics = {
                enable = false, -- Disable all diagnostics from lua_ls
                -- globals = { "vim" },
            },
            workspace = {
                library = {
                    vim.fn.expand("$VIMRUNTIME/lua"),
                    vim.fn.expand("$VIMRUNTIME/lua/vim/lsp"),
                    vim.fn.stdpath("data") .. "/lazy/ui/nvchad_types",
                    vim.fn.stdpath("data") .. "/lazy/lazy.nvim/lua/lazy",
                    "${3rd}/love2d/library",
                },
                maxPreload = 100000,
                preloadFileSize = 10000,
            },
        },
    },
})

-- Fortran LSP (fortls) - robust config that always finds a root
vim.lsp.config("fortls", {
    on_attach = on_attach,
    on_init = on_init,
    capabilities = capabilities,

    --    -- Use Mason-installed fortls if PATH is an issue
    --    cmd = (function()
    --        local mason_fortls = vim.fn.stdpath("data") .. "/mason/bin/fortls"
    --        if vim.loop.fs_stat(mason_fortls) then
    --            return {
    --                mason_fortls,
    --                "--hover_signature",
    --                "--hover_language=fortran",
    --                "--use_signature_help",
    --                "--lowercase_intrinsics",
    --                "--incremental_sync",
    --                "--enable_code_actions",
    --                "--nthreads=4",
    --            }
    --        end
    --        return {
    --            "fortls",
    --            "--hover_signature",
    --            "--hover_language=fortran",
    --            "--use_signature_help",
    --            "--lowercase_intrinsics",
    --            "--incremental_sync",
    --            "--enable_code_actions",
    --            "--nthreads=4",
    --        }
    --    end)(),

    filetypes = { "fortran" },

    --    -- IMPORTANT: if no markers are found, fall back to file directory
    --    root_dir = function(fname)
    --        local root = vim.fs.root(fname, {
    --            ".fortls",
    --            ".fortlsrc",
    --            ".fortls.json",
    --            ".git",
    --            "CMakeLists.txt",
    --            "Makefile",
    --        })
    --        return root or vim.fs.dirname(fname)
    --    end,

    settings = {
        fortls = {
            hover_signature = true,
            signature_help = true,
            enable_code_actions = true,
            autocomplete_no_prefix = false,
            autocomplete_name_only = false,
            use_clang_format = false,
        },
    },
})

-- vim.lsp.enable(lspconfig.servers)
