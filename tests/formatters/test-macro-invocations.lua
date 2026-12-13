-- OpenFOAM formatter tests: macro-invocations
local macros = require("configs.openfoam-macros")

-- Test macro invocation extraction.

local invocation_names = {
    STRINGIFY = true,
    MULTIPLY = true,
    TypeName = true,
    forAll = true,
    FOAM_DEPRECATED_FOR = true,
    addToRunTimeSelectionTable = true,
}

local invocation_input = [=[
void test()
{
    TypeName("example");

    scalar value = MULTIPLY(a, b);

    const char* text = STRINGIFY(a*b);

    forAll(field, i)
    {
        field[i] = 0;
    }

    calculate(a, b);

    // STRINGIFY(fake)

    const char* message = "MULTIPLY(a, b)";
}
]=]

local invocations, invocation_error = macros.get_invocations(invocation_input, invocation_names)

assert(invocations, "Macro invocation extraction failed:\n" .. tostring(invocation_error))

assert(#invocations == 4, "Incorrect number of macro invocations: " .. tostring(#invocations))

local expected_invocations = {
    {
        name = "TypeName",
        arguments = '"example"',
    },
    {
        name = "MULTIPLY",
        arguments = "a, b",
    },
    {
        name = "STRINGIFY",
        arguments = "a*b",
    },
    {
        name = "forAll",
        arguments = "field, i",
    },
}

for i, expected in ipairs(expected_invocations) do
    local actual = invocations[i]

    assert(actual.name == expected.name, "Incorrect macro name at invocation " .. i)

    assert(
        actual.arguments == expected.arguments,
        "Incorrect macro arguments at invocation "
            .. i
            .. "\nExpected: "
            .. expected.arguments
            .. "\nActual:   "
            .. actual.arguments
    )
end

print("Macro invocation extraction tests passed")

-- Test nested macro invocations.

local nested_input = "STRINGIFY(MULTIPLY(a, b));\n"

local nested_invocations = assert(macros.get_invocations(nested_input, invocation_names))

assert(#nested_invocations == 2)

assert(nested_invocations[1].name == "STRINGIFY")

assert(nested_invocations[1].arguments == "MULTIPLY(a, b)")

assert(nested_invocations[2].name == "MULTIPLY")

assert(nested_invocations[2].arguments == "a, b")

print("Nested macro invocation tests passed")

-- Test nested ordinary function calls.

local nested_function = "STRINGIFY(calculate(a*b, c));\n"

local nested_function_invocations = assert(macros.get_invocations(nested_function, invocation_names))

assert(#nested_function_invocations == 1)

assert(nested_function_invocations[1].arguments == "calculate(a*b, c)")

print("Nested function argument tests passed")

-- Test multiline macro invocations.

local multiline_macro = [[
addToRunTimeSelectionTable
(
    baseType,
    derivedType,
    dictionary
);
]]

local multiline_invocations = assert(macros.get_invocations(multiline_macro, invocation_names))

assert(#multiline_invocations == 1)

assert(multiline_invocations[1].name == "addToRunTimeSelectionTable")

assert(multiline_invocations[1].arguments == "\n" .. "    baseType,\n" .. "    derivedType,\n" .. "    dictionary\n")

print("Multiline macro invocation tests passed")

-- Test parentheses inside strings and comments.

local literal_macro = [=[
STRINGIFY("a)b", /* ( */ calculate(a));
]=]

local literal_invocations = assert(macros.get_invocations(literal_macro, invocation_names))

assert(#literal_invocations == 1)

assert(literal_invocations[1].arguments == '"a)b", /* ( */ calculate(a)')

print("Macro literal and comment tests passed")

-- Test comments between the name and arguments.

local commented_macro = "STRINGIFY /* comment */ (a*b);\n"

local commented_invocations = assert(macros.get_invocations(commented_macro, invocation_names))

assert(#commented_invocations == 1)

assert(commented_invocations[1].arguments == "a*b")

print("Macro invocation comment tests passed")

-- Test empty macro arguments.

local empty_invocations = assert(macros.get_invocations("MULTIPLY();\n", invocation_names))

assert(#empty_invocations == 1)
assert(empty_invocations[1].arguments == "")

print("Empty macro argument tests passed")

-- Reject unbalanced macro invocations.

local invalid_invocations, invalid_reason = macros.get_invocations("STRINGIFY(calculate(a, b);\n", invocation_names)

assert(invalid_invocations == nil, "Unbalanced macro invocation was accepted")

assert(invalid_reason ~= nil, "Unbalanced invocation did not report a reason")

print("Unbalanced macro invocation tests passed")

-- Test automatic use of the bundled inventory.

local automatic_invocations = assert(macros.get_invocations("FOAM_DEPRECATED_FOR(2022-05, replacement)\n"))

assert(#automatic_invocations == 1)

assert(automatic_invocations[1].name == "FOAM_DEPRECATED_FOR")

assert(automatic_invocations[1].arguments == "2022-05, replacement")

print("Automatic macro inventory tests passed")
