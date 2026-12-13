-- Generate an inventory of function-like
-- OpenFOAM preprocessor macros.
--
-- Usage:
-- nvim --headless -l scripts/generate-openfoam-macros.lua

local root = arg[1] or vim.env.FOAM_SRC

if not root or root == "" then
    io.stderr:write("OpenFOAM source directory not specified.\n" .. "Set FOAM_SRC or provide a directory.\n")

    os.exit(1)
end

local uv = vim.uv

local macros = {}

local stats = {
    directories = 0,
    files = 0,
    definitions = 0,
    errors = 0,
}

local extensions = {
    H = true,
    C = true,
    h = true,
    c = true,
    hpp = true,
    cpp = true,
    hxx = true,
    cxx = true,
    ipp = true,
    tpp = true,
    inl = true,
}

local function read_file(filename)
    local file, err = io.open(filename, "rb")

    if not file then
        return nil, err
    end

    local source = file:read("*a")
    file:close()

    return source
end

local function extract_macros(source)
    -- Normalize Windows line endings.
    source = source:gsub("\r\n", "\n")

    -- Perform preprocessor line splicing.
    source = source:gsub("\\\n", "")

    for line in (source .. "\n"):gmatch("(.-)\n") do
        local name = line:match("^[ \t]*#[ \t]*define[ \t]+" .. "([%a_][%w_]*)%(")

        if name then
            macros[name] = true

            stats.definitions = stats.definitions + 1
        end
    end
end

local function process_file(filename)
    local extension = filename:match("%.([^./]+)$")

    if not extension or not extensions[extension] then
        return
    end

    local source, err = read_file(filename)

    if not source then
        stats.errors = stats.errors + 1

        io.stderr:write("Cannot read " .. filename .. ": " .. tostring(err) .. "\n")

        return
    end

    stats.files = stats.files + 1

    extract_macros(source)
end

local function scan_directory(path)
    local handle, err = uv.fs_scandir(path)

    if not handle then
        stats.errors = stats.errors + 1

        io.stderr:write("Cannot scan " .. path .. ": " .. tostring(err) .. "\n")

        return
    end

    stats.directories = stats.directories + 1

    while true do
        local name, kind = uv.fs_scandir_next(handle)

        if not name then
            break
        end

        local filename = path .. "/" .. name

        if kind == "directory" then
            -- Avoid duplicated OpenFOAM headers
            -- and repository metadata.
            if name ~= "lnInclude" and name ~= ".git" then
                scan_directory(filename)
            end
        elseif kind == "file" then
            process_file(filename)
        end

        -- Symbolic links are intentionally ignored.
    end
end

scan_directory(root)

-- Sort unique macro names.

local names = {}

for name in pairs(macros) do
    names[#names + 1] = name
end

table.sort(names)

-- Report statistics to stderr so that stdout
-- contains only the macro inventory.

io.stderr:write(
    "OpenFOAM macro inventory\n"
        .. "========================\n"
        .. "Source:      "
        .. root
        .. "\n"
        .. "Directories: "
        .. stats.directories
        .. "\n"
        .. "Files:       "
        .. stats.files
        .. "\n"
        .. "Definitions: "
        .. stats.definitions
        .. "\n"
        .. "Unique:      "
        .. #names
        .. "\n"
        .. "Errors:      "
        .. stats.errors
        .. "\n"
)

if stats.errors > 0 then
    os.exit(1)
end

for _, name in ipairs(names) do
    io.stdout:write(name .. "\n")
end

io.stdout:flush()

os.exit(0)
