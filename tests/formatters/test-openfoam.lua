-- Run all OpenFOAM formatter tests. Individual files can also be run with -l.
-- Resolve the directory from this script, not from the working directory.
local script = debug.getinfo(1, "S").source
assert(script:sub(1, 1) == "@", "Expected a file-backed test runner")
local directory = vim.fs.dirname(script:sub(2)) or "."

local tests = {
    "test-parentheses.lua",
    "test-includes-and-indentation.lua",
    "test-operators.lua",
    "test-streams.lua",
    "test-equations.lua",
    "test-pipeline.lua",
    "test-line-continuations.lua",
    "test-screening.lua",
    "test-lexer.lua",
    "test-lexer-cache.lua",
    "test-treesitter-cache.lua",
    "test-classes.lua",
    "test-colons.lua",
    "test-templates.lua",
    "test-control.lua",
    "test-safety.lua",
    "test-preprocessor.lua",
    "test-macro-inventory.lua",
    "test-macro-invocations.lua",
    "test-macro-verification.lua",
    "test-macro-restoration.lua",
    "test-positions.lua",
}

for _, name in ipairs(tests) do
    io.stdout:write("\nRunning " .. name .. "\n")
    io.stdout:flush()
    dofile(directory .. "/" .. name)
end

print("All tests passed")
