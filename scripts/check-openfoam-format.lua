local formatter = require("configs.openfoam-format")

local stats = {
    identical = 0,
    modified = 0,
    skipped = 0,
    rejected = 0,
    failed = 0,
}

local function read_file(filename)
    local file = assert(io.open(filename, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end

local function check_file(filename)
    local source = read_file(filename)

    local start = vim.uv.hrtime()

    -- Check for unsupported source constructs
    -- using the shared formatter screening policy.

    local skip_reason = formatter.get_skip_reason(source)

    if skip_reason then
        stats.skipped = stats.skipped + 1

        print("SKIP  " .. filename)
        print("      " .. skip_reason)

        return
    end

    -- First formatting pass.

    local output, format_error = formatter.format(source, filename)

    if format_error then
        stats.rejected = stats.rejected + 1

        print("REJECT  " .. filename)
        print("        " .. tostring(format_error))

        return
    end

    -- Independently verify lexical token preservation.

    local valid, reason = formatter.verify_tokens(source, output)

    if not valid then
        stats.failed = stats.failed + 1

        print("FAIL  " .. filename)
        print("      Lexical verification failed:")
        print("      " .. tostring(reason))

        return
    end

    -- Confirm that the formatted source remains supported.

    local output_skip_reason = formatter.get_skip_reason(output)

    if output_skip_reason then
        stats.failed = stats.failed + 1

        print("FAIL  " .. filename)
        print("      Formatted source became unsupported:")
        print("      " .. output_skip_reason)

        return
    end

    -- Second formatting pass: test idempotence.

    local second, second_error = formatter.format(output, filename)

    if second_error then
        stats.rejected = stats.rejected + 1

        print("REJECT  " .. filename)
        print("        Second formatting pass:")
        print("        " .. tostring(second_error))

        return
    end

    local elapsed = (vim.uv.hrtime() - start) / 1e6

    if second ~= output then
        stats.failed = stats.failed + 1

        print("FAIL  " .. filename)
        print("      Formatter is not idempotent")

        return
    end

    -- Check for an exact match.

    if output == source then
        stats.identical = stats.identical + 1

        print(string.format("PASS  %s (%.0f ms)", filename, elapsed))

        return
    end

    -- Calculate formatting differences.

    local changes = vim.diff(source, output, {
        result_type = "indices",
        algorithm = "histogram",
    })

    local added = 0
    local removed = 0

    for _, change in ipairs(changes) do
        removed = removed + change[2]
        added = added + change[4]
    end

    stats.modified = stats.modified + 1

    print(string.format("DIFF  %s (+%d/-%d, %.0f ms)", filename, added, removed, elapsed))
end

-- Check command-line arguments.

if #arg == 0 then
    io.stderr:write(
        "Usage: nvim --headless -l "
            .. "scripts/check-openfoam-format.lua FILE...\n"
            .. "   or: nvim --headless -l "
            .. "scripts/check-openfoam-format.lua --file-list LIST\n"
    )

    os.exit(1)
end

-- Obtain source filenames.

local filenames = {}

if arg[1] == "--file-list" then
    if #arg ~= 2 then
        error("Expected exactly one file-list filename")
    end

    for filename in io.lines(arg[2]) do
        if filename ~= "" then
            filenames[#filenames + 1] = filename
        end
    end
else
    filenames = arg
end

if #filenames == 0 then
    error("No source files specified")
end

print("Source files to check: " .. #filenames)

-- Process each source file.
for _, filename in ipairs(filenames) do
    local ok, err = pcall(check_file, filename)

    if not ok then
        stats.failed = stats.failed + 1

        print("FAIL  " .. filename)
        print("      " .. tostring(err))
    end
end

-- Calculate regression statistics.

local processed = stats.identical + stats.modified

local total = processed + stats.skipped + stats.rejected + stats.failed

io.stdout:write("\n")
io.stdout:write("========================================\n")
io.stdout:write("OpenFOAM formatting regression results\n")
io.stdout:write("========================================\n")

io.stdout:write("Total files:  " .. total .. "\n")
io.stdout:write("Identical:    " .. stats.identical .. "\n")
io.stdout:write("Modified:     " .. stats.modified .. "\n")
io.stdout:write("Skipped:      " .. stats.skipped .. "\n")
io.stdout:write("Rejected:     " .. stats.rejected .. "\n")
io.stdout:write("Failed:       " .. stats.failed .. "\n")

if processed > 0 then
    io.stdout:write(string.format("Exact match:  %.1f%%\n", 100 * stats.identical / processed))
else
    io.stdout:write("Exact match:  N/A\n")
end

if total > 0 then
    io.stdout:write(string.format("Coverage:     %.1f%%\n", 100 * processed / total))
end

io.stdout:flush()

-- Return a nonzero exit status for rejected
-- formatting or unexpected failures.

os.exit((stats.failed > 0 or stats.rejected > 0) and 1 or 0)
