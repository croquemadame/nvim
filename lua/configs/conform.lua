local options = {
    formatters_by_ft = {
        lua = { "stylua" },
        c = { "clang-format" },
        cpp = {
            "openfoam",
            lsp_format = "never",
        },
        python = { "isort", "black" },
        fortran = { "fprettify" },
        -- css = { "prettier" },
        -- html = { "prettier" },
    },
    formatters = {
        -- OpenFOAM C++ formatter
        openfoam = {
            command = vim.v.progpath,
            args = {
                "--headless",
                "-l",
                vim.fn.stdpath("config")
                    .. "/scripts/format-openfoam.lua",
                "--stdin",
                "$FILENAME",
            },
            stdin = true,
        },

        -- C & C++
        ["clang-format"] = {
            prepend_args = {
                [[-style={BasedOnStyle: LLVM, AlignAfterOpenBracket: Align, IndentWidth: 4, TabWidth: 4, UseTab: Never, AccessModifierOffset: -4, NamespaceIndentation: None, IndentCaseLabels: true, IndentGotoLabels: false, IndentPPDirectives: BeforeHash, SpaceBeforeParens: ControlStatements, SpacesInAngles: false, SpacesInSquareBrackets: false, SpaceAfterCStyleCast: true, SpaceBeforeAssignmentOperators: true, SpaceBeforeRangeBasedForLoopColon: true, KeepEmptyLinesAtTheStartOfBlocks: false, MaxEmptyLinesToKeep: 1, BreakBeforeBraces: Allman, AllowShortFunctionsOnASingleLine: Empty, AllowShortIfStatementsOnASingleLine: Never, AllowShortLoopsOnASingleLine: false, AllowShortBlocksOnASingleLine: Empty, ColumnLimit: 110, BinPackArguments: false, BinPackParameters: false, PenaltyBreakBeforeFirstCallParameter: 1000, PenaltyReturnTypeOnItsOwnLine: 60, PenaltyBreakComment: 60, PenaltyExcessCharacter: 50, PenaltyIndentedWhitespace: 0, BreakBeforeBinaryOperators: NonAssignment, AlignOperands: true, AlignConsecutiveAssignments: false, AlignConsecutiveDeclarations: false, AlignEscapedNewlines: Left, PointerAlignment: Left, ReferenceAlignment: Left, BreakConstructorInitializers: AfterColon, ConstructorInitializerAllOnOneLineOrOnePerLine: true, ConstructorInitializerIndentWidth: 4, AlwaysBreakTemplateDeclarations: Yes, SortIncludes: false, IncludeBlocks: Preserve, ReflowComments: false, CommentPragmas: '^ *clang-format:? +off|on|begin|end', Cpp11BracedListStyle: true, SortUsingDeclarations: false, DerivePointerAlignment: false}]],
                --                "-style={ \
                --                         BasedOnStyle: GNU, \
                --                         AlignAfterOpenBracket: Align, \
                --                         IndentWidth: 4, \
                --                         TabWidth: 4, \
                --                         UseTab: Never, \
                --                         AccessModifierOffset: 0, \
                --                         IndentAccessModifiers: true, \
                --                         PackConstructorInitializers: Never}",
            },
        },
        -- -- Golang
        -- ["goimports-reviser"] = {
        --     prepend_args = { "-rm-unused" },
        -- },
        -- golines = {
        --     prepend_args = { "--max-len=80" },
        -- },
        -- -- Lua
        -- stylua = {
        --     prepend_args = {
        --         "--column-width", "80",
        --         "--line-endings", "Unix",
        --         "--indent-type", "Spaces",
        --         "--indent-width", "4",
        --         "--quote-style", "AutoPreferDouble",
        --     },
        --},
        -- Fortran formatter
        fprettify = {
            command = "fprettify",
            args = {
                "--indent",
                "4",
                "--line-length",
                "100",
                "--whitespace",
                "2",
                "--enable-decl",
                "--c-relations",
                "--strip-comments=false",
            },
            stdin = true,
        },
        -- Python
        black = {
            prepend_args = {
                "--fast",
                "--line-length",
                "80",
            },
        },
        isort = {
            prepend_args = {
                "--profile",
                "black",
            },
        },
    },

    format_on_save = function(bufnr)
        -- OpenFOAM formatting with no LSP fallback.
        if vim.bo[bufnr].filetype == "cpp" then
            return {
                timeout_ms = 10000,
                lsp_format = "never",
            }
        end

        return {
            timeout_ms = 2000,
            lsp_fallback = true,
        }
    end,
}

return options
--require("conform").setup(options)
