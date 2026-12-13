-- OpenFOAM formatter tests: safety
local formatter = require("configs.openfoam-format")

-- Test mandatory final lexical verification.

local safety_input = [[
void test()
{
    scalar a = b*c;
}
]]

-- Temporarily replace one formatting stage
-- with a deliberately unsafe transformation.
local saved_formatter = formatter.format_binary_operators

formatter.format_binary_operators = function(source)
    return source:gsub("b%s*%*%s*c", "b/c")
end

local safety_ok, safety_output, safety_error = pcall(formatter.format, safety_input, "safety-test.C")

-- Always restore the original formatting function.
formatter.format_binary_operators = saved_formatter

assert(safety_ok, "Safety test raised an unexpected error: " .. tostring(safety_output))

assert(safety_output == safety_input, "Unsafe formatting was not rejected")

assert(safety_error ~= nil, "Unsafe formatting did not report a reason")

-- Ensure the normal formatter still works.
local normal_output = formatter.format(safety_input, "test.C")

local normal_valid, normal_error = formatter.verify_tokens(safety_input, normal_output)

assert(normal_valid, "Normal formatting failed verification: " .. tostring(normal_error))

print("Mandatory final verification tests passed")
