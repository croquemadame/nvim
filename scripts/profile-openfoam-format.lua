local formatter = require("configs.openfoam-format")
local lexer = require("configs.openfoam-lexer")
local macros = require("configs.openfoam-macros")
local positions = require("configs.openfoam-positions")
local treesitter = require("configs.openfoam-treesitter")

local hrtime = vim.uv.hrtime

local statistics = {}
local stack = {}
local originals = {}

local function pack(...)
    return {
        n = select("#", ...),
        ...,
    }
end

-- ============================================================
-- Function instrumentation
-- ============================================================

local function instrument(module, prefix, name)
    local original = module[name]

    assert(type(original) == "function", "Cannot profile " .. prefix .. "." .. name)

    local label = prefix .. "." .. name

    local stat = {
        name = label,
        calls = 0,
        total = 0,
        self = 0,
        maximum = 0,
    }

    statistics[label] = stat

    originals[#originals + 1] = {
        module = module,
        name = name,
        original = original,
    }

    module[name] = function(...)
        local frame = {
            children = 0,
        }

        stack[#stack + 1] = frame

        local start = hrtime()

        -- Preserve all return values, including nil values.
        local results = pack(pcall(original, ...))

        local elapsed = hrtime() - start

        stack[#stack] = nil

        stat.calls = stat.calls + 1
        stat.total = stat.total + elapsed

        stat.self = stat.self + elapsed - frame.children

        stat.maximum = math.max(stat.maximum, elapsed)

        -- Attribute this function's inclusive execution
        -- time to its parent.
        local parent = stack[#stack]

        if parent then
            parent.children = parent.children + elapsed
        end

        if not results[1] then
            error(results[2], 0)
        end

        return unpack(results, 2, results.n)
    end
end

local function instrument_functions(module, prefix, names)
    for _, name in ipairs(names) do
        instrument(module, prefix, name)
    end
end

-- ============================================================
-- Main formatting pipeline
-- ============================================================

instrument_functions(formatter, "formatter", {
    "format",
    "get_skip_reason",
    "has_raw_string_literals",
    "has_line_continuations",
    "get_base_indent",
    "restore_base_indent",
    "run_clang_format",
    "format_parentheses",
    "format_control_parentheses",
    "format_logical_operators",
    "format_colons",
    "format_template_brackets",
    "format_includes",
    "format_binary_operators",
    "format_streams",
    "format_stream_continuations",
    "join_short_streams",
    "format_equations",
    "format_equation_operands",
    "restore_class_layout",
    "verify_tokens",
    "get_preprocessor_directives",
    "verify_preprocessor_directives",
})

-- ============================================================
-- Independent lexical scanner
-- ============================================================

instrument_functions(lexer, "lexer", {
    "tokenize",
    "verify",
    "get_line_offsets",
    "get_positioned_tokens",
    "map_tokens",
})

-- ============================================================
-- Macro protection
-- ============================================================

instrument_functions(macros, "macros", {
    "load_inventory",
    "discover_local_macros",
    "get_macro_names",
    "get_invocations",
    "normalize_arguments",
    "verify",
    "restore_arguments",
})

-- ============================================================
-- Source-position protection
-- ============================================================

instrument_functions(positions, "positions", {
    "get_sensitive_tokens",
    "has_line_directives",
    "verify",
})

-- ============================================================
-- Tree-sitter parser creation
-- ============================================================

instrument(treesitter, "tree_cache", "get_root")

instrument(vim.treesitter, "treesitter", "get_string_parser")

-- ============================================================
-- Tree-sitter syntax-tree parsing
-- ============================================================

local LanguageTree = require("vim.treesitter.languagetree")

instrument(LanguageTree, "treesitter", "parse")

-- ============================================================
-- File reading
-- ============================================================

local function read_file(filename)
    local file, err = io.open(filename, "rb")

    if not file then
        error(err)
    end

    local source = file:read("*a")

    file:close()

    return source
end

-- ============================================================
-- Profile individual source files
-- ============================================================

local processed = 0
local skipped = 0
local rejected = 0
local failed = 0

local function profile_file(filename)
    local source = read_file(filename)

    -- Screen files before starting the two formatting passes.
    -- Include screening costs in the aggregate profile.
    local skip_reason = formatter.get_skip_reason(source)

    if skip_reason then
        skipped = skipped + 1

        print("SKIP  " .. filename)
        print("      " .. skip_reason)

        return
    end

    local start = hrtime()

    -- First formatting pass.
    local output, reason = formatter.format(source, filename)

    if reason then
        rejected = rejected + 1

        print("REJECT  " .. filename)
        print("        " .. tostring(reason))

        return
    end

    local first_elapsed = (hrtime() - start) / 1e6

    -- Second formatting pass.
    start = hrtime()

    local second, second_reason = formatter.format(output, filename)

    local second_elapsed = (hrtime() - start) / 1e6

    if second_reason then
        rejected = rejected + 1

        print("REJECT  " .. filename)
        print("        " .. tostring(second_reason))

        return
    end

    if second ~= output then
        failed = failed + 1

        print("FAIL  " .. filename)
        print("      Formatter is not idempotent")

        return
    end

    processed = processed + 1

    print(
        string.format(
            "PROFILE  %s\n" .. "         First: %8.2f ms" .. "  Second: %8.2f ms" .. "  Total: %8.2f ms",
            filename,
            first_elapsed,
            second_elapsed,
            first_elapsed + second_elapsed
        )
    )
end

-- ============================================================
-- Performance report
-- ============================================================

local function report()
    local rows = {}

    for _, stat in pairs(statistics) do
        if stat.calls > 0 then
            rows[#rows + 1] = stat
        end
    end

    table.sort(rows, function(a, b)
        return a.self > b.self
    end)

    local total_self = 0

    for _, stat in ipairs(rows) do
        total_self = total_self + stat.self
    end

    print("")
    print(string.rep("=", 112))
    print("OpenFOAM formatter performance profile")
    print(string.rep("=", 112))

    print(
        string.format(
            "%-42s %8s %12s %12s %10s %9s",
            "Function",
            "Calls",
            "Total (ms)",
            "Self (ms)",
            "Avg (ms)",
            "Self (%)"
        )
    )

    print(string.rep("-", 112))

    for _, stat in ipairs(rows) do
        local percent = 0

        if total_self > 0 then
            percent = 100 * stat.self / total_self
        end

        print(
            string.format(
                "%-42s %8d %12.2f %12.2f %10.3f %8.2f%%",
                stat.name,
                stat.calls,
                stat.total / 1e6,
                stat.self / 1e6,
                stat.total / stat.calls / 1e6,
                percent
            )
        )
    end

    print(string.rep("-", 112))

    print(string.format("Total measured self time: %.2f ms", total_self / 1e6))

    print("")
    print("Processed: " .. processed)
    print("Skipped:   " .. skipped)
    print("Rejected:  " .. rejected)
    print("Failed:    " .. failed)

    local format_stat = statistics["formatter.format"]

    if format_stat and format_stat.calls > 0 then
        print(string.format("Formatting calls: %d", format_stat.calls))

        print(string.format("Average formatting call: %.2f ms", format_stat.total / format_stat.calls / 1e6))

        print(string.format("Maximum formatting call: %.2f ms", format_stat.maximum / 1e6))
    end
end

-- ============================================================
-- Main
-- ============================================================

for _, filename in ipairs(arg) do
    local ok, err = pcall(profile_file, filename)

    if not ok then
        failed = failed + 1

        print("FAIL  " .. filename)
        print("      " .. tostring(err))
    end
end

-- Restore the original functions.
for i = #originals, 1, -1 do
    local entry = originals[i]

    entry.module[entry.name] = entry.original
end

report()

if failed > 0 or rejected > 0 then
    os.exit(1)
end

os.exit(0)
