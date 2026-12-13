local formatter = require("configs.openfoam-format")

local function fail(message)
    io.stderr:write(tostring(message) .. "\n")
    io.stderr:flush()
    os.exit(1)
end

local function usage()
    fail(
        "Usage: nvim --headless -l "
        .. "scripts/format-openfoam.lua FILE\n"
        .. "   or: nvim --headless -l "
        .. "scripts/format-openfoam.lua --stdin FILE"
    )
end

-- Determine input mode and source filename.

local stdin_mode = arg[1] == "--stdin"
local filename

if stdin_mode then
    if #arg ~= 2 then
        usage()
    end

    filename = arg[2]
else
    if #arg ~= 1 then
        usage()
    end

    filename = arg[1]
end

-- Read the source.

local source
local read_error

if stdin_mode then
    source, read_error = io.stdin:read("*a")
else
    local file, open_error = io.open(filename, "rb")

    if not file then
        fail(open_error)
    end

    source, read_error = file:read("*a")

    file:close()
end

if source == nil then
    fail(read_error or "Unable to read source")
end

-- Execute the formatting pipeline.

local ok, output, reason =
    pcall(formatter.format, source, filename)

if not ok then
    fail(output)
end

-- Reject unsafe formatting results.

if reason then
    fail(reason)
end

if type(output) ~= "string" then
    fail("Formatter did not return a string")
end

-- Write only the resulting source to stdout.

io.stdout:write(output)
io.stdout:flush()
