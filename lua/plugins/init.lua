return {
    {
        "nvim-treesitter/nvim-treesitter",
        branch = "main",
        lazy = false,
        build = ":TSUpdate",
        config = function()
            require("configs.treesitter")
        end,
    },
    --    {
    --        "nvim-treesitter/nvim-treesitter",
    --        event = { "BufReadPre", "BufNewFile" },
    --        config = function()
    --           require("configs.treesitter")
    --        end,
    --    },
    -- These are some examples, uncomment them if you want to see them work!
    {
        "neovim/nvim-lspconfig",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            require("nvchad.configs.lspconfig").defaults()
            require("configs.lspconfig")
        end,
    },
    {
        "mason-org/mason-lspconfig.nvim",
        event = "VeryLazy",
        dependencies = { { "mason-org/mason.nvim", opts = {} }, "nvim-lspconfig" },
        config = function()
            require("configs.mason-lspconfig")
        end,
    },
    {
        "mfussenegger/nvim-lint",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            require("configs.lint")
        end,
    },
    {
        "nvim-neotest/nvim-nio",
    },
    {
        "rcarriga/nvim-dap-ui",
        event = "VeryLazy",
        dependencies = {
            "mfussenegger/nvim-dap",
            "nvim-neotest/nvim-nio",
        },
        config = function()
            local dap = require("dap")
            local dapui = require("dapui")
            dapui.setup()
            dap.listeners.after.event_initialized["dapui_config"] = function()
                dapui.open()
            end
            dap.listeners.before.event_terminated["dapui_config"] = function()
                dapui.close()
            end
            dap.listeners.before.event_exited["dapui_config"] = function()
                dapui.close()
            end
        end,
    },
    {
        "mfussenegger/nvim-dap",
        config = function(_, _)
            require("configs.dap")
            local dap = require("dap")
            local home = os.getenv("HOME")
            local codelldb_path = home .. "/.local/share/nvim/mason/bin/codelldb"
            dap.adapters.codelldb = {
                type = "server",
                port = "${port}",
                executable = {
                    command = codelldb_path,
                    args = { "--port", "${port}" },
                    -- On windows you may have to uncomment this:
                    -- detached = false,
                },
            }
            dap.configurations.cpp = {
                {
                    name = "Launch file",
                    type = "codelldb",
                    request = "launch",
                    program = function()
                        local exedir = os.getenv("FOAM_USER_APPBIN")
                        if exedir ~= nil then
                            return vim.fn.input("Path to executable: ", exedir .. "/", "file")
                        else
                            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
                        end
                    end,
                    -- Adjust as needed
                    cwd = "${workspaceFolder}",
                    stopOnEntry = false,
                    args = {},
                    breakpointMode = "file",
                    env = function()
                        local variables = {}
                        for k, v in pairs(vim.fn.environ()) do
                            variables[string.format("%s", k)] = string.format("%s", v)
                        end
                        return variables
                    end,
                    initCommands = { "settings set target.disable-aslr false" },
                },
            }
            dap.configurations.c = dap.configurations.cpp
            dap.set_log_level("DEBUG")
        end,
    },
    {
        "mfussenegger/nvim-dap-python",
        ft = "python",
        dependencies = {
            "mfussenegger/nvim-dap",
            "rcarriga/nvim-dap-ui",
        },
        config = function()
            require("configs.dap-python")
        end,
    },
    {
        "jay-babu/mason-nvim-dap.nvim",
        event = "VeryLazy",
        config = function()
            require("configs.mason-dap")
        end,
    },
    {
        "rshkarin/mason-nvim-lint",
        event = "VeryLazy",
        dependencies = { "nvim-lint" },
        config = function()
            require("configs.mason-lint")
        end,
    },
    {
        "stevearc/conform.nvim",
        -- event = "BufWritePre", -- uncomment for format on save
        opts = require("configs.conform"),
    },
    {
        "zapling/mason-conform.nvim",
        event = "VeryLazy",
        dependencies = { "conform.nvim" },
        config = function()
            require("configs.mason-conform")
        end,
    },
    {
        "zk-org/zk-nvim",
        ft = "markdown", -- optional but recommended (only load for markdown)
        config = function()
            require("zk").setup({
                picker = "snacks_picker",

                picker_options = {
                    snacks_picker = {
                        layout = {
                            preset = "ivy",
                        },
                    },
                },

                lsp = {
                    config = {
                        name = "zk",
                        cmd = { "zk", "lsp" },
                        filetypes = { "markdown" },
                    },

                    auto_attach = {
                        enabled = true,
                    },
                },
            })
        end,
    },
    {
        "nickjvandyke/opencode.nvim",
        version = "*",

        keys = {
            -- Ask with @this and auto-submit
            {
                "<leader>oa",
                function()
                    require("opencode").ask("@this: ", { submit = true })
                end,
                mode = { "n", "x" },
                desc = "Opencode: Ask (@this)",
            },

            -- Ask without auto-submit (edit prompt first)
            {
                "<leader>oA",
                function()
                    require("opencode").ask("@this: ")
                end,
                mode = { "n", "x" },
                desc = "Opencode: Ask (edit first)",
            },

            -- Open action picker
            {
                "<leader>ox",
                function()
                    require("opencode").select()
                end,
                mode = { "n", "x" },
                desc = "Opencode: Action picker",
            },

            -- Toggle session window
            {
                "<leader>ot",
                function()
                    require("opencode").toggle()
                end,
                mode = { "n", "t" },
                desc = "Opencode: Toggle window",
            },

            -- Add motion/range to opencode
            {
                "<leader>or",
                function()
                    return require("opencode").operator("@this ")
                end,
                mode = { "n", "x" },
                expr = true,
                desc = "Opencode: Add motion",
            },

            -- Add current line
            {
                "<leader>ol",
                function()
                    return require("opencode").operator("@this ") .. "_"
                end,
                mode = "n",
                expr = true,
                desc = "Opencode: Add line",
            },

            -- Scroll session up
            {
                "<leader>ou",
                function()
                    require("opencode").command("session.half.page.up")
                end,
                mode = "n",
                desc = "Opencode: Scroll up",
            },

            -- Scroll session down
            {
                "<leader>od",
                function()
                    require("opencode").command("session.half.page.down")
                end,
                mode = "n",
                desc = "Opencode: Scroll down",
            },
        },
        dependencies = {
            {
                -- `snacks.nvim` integration is recommended, but optional.
                ---@module 'snacks' <- Loads `snacks.nvim` types for configuration intellisense.
                "folke/snacks.nvim",
                --lazy = false,
                optional = false,
                opts = {
                    -- Enhances `ask()`.
                    input = {},
                    -- Enhances `select()`.
                    picker = {
                        actions = {
                            opencode_send = function(...)
                                return require("opencode").snacks_picker_send(...)
                            end,
                        },
                        win = {
                            input = {
                                keys = {
                                    ["<a-a>"] = { "opencode_send", mode = { "n", "i" } },
                                },
                            },
                        },
                    },
                    -- Enables the `snacks` provider.
                    terminal = {},
                },
            },
        },
        config = function()
            ---@type opencode.Opts
            vim.g.opencode_opts = {
                provider = {
                    --enabled = "terminal",
                    enabled = "snacks",
                    --terminal = {
                    --  }
                },
            }
            -- Required for `opts.events.reload`.
            vim.o.autoread = true

            local function kill_opencode_in_cwd()
                local cwd = vim.fn.getcwd()

                -- Get PIDs of opencode processes (macOS: pgrep -x matches exact name)
                local pids = vim.fn.systemlist({ "pgrep", "-x", "opencode" })
                if vim.v.shell_error ~= 0 then
                    return
                end

                for _, pid in ipairs(pids) do
                    -- Ask lsof for the process current working directory
                    -- Output example line: "n/Users/jsalazar/path"
                    local out = vim.fn.systemlist({ "lsof", "-a", "-p", pid, "-d", "cwd", "-Fn" })
                    local proc_cwd
                    for _, line in ipairs(out) do
                        if line:sub(1, 1) == "n" then
                            proc_cwd = line:sub(2)
                            break
                        end
                    end

                    -- Kill only if the opencode process is running in (or under) our cwd
                    if proc_cwd and (proc_cwd == cwd or proc_cwd:sub(1, #cwd + 1) == cwd .. "/") then
                        -- Try graceful termination first
                        vim.fn.system({ "kill", "-TERM", pid })
                        -- If still alive, force kill
                        vim.fn.system({ "kill", "-KILL", pid })
                    end
                end
            end

            vim.api.nvim_create_autocmd({ "VimLeavePre", "ExitPre" }, {
                callback = function()
                    -- Best-effort stop via plugin (if loaded)…
                    pcall(function()
                        require("opencode").stop()
                    end)
                    -- …and guaranteed cleanup even if plugin wasn't loaded
                    pcall(kill_opencode_in_cwd)
                end,
            })
        end,
    },
}
