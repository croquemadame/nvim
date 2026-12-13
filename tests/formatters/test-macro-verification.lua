-- OpenFOAM formatter tests: macro-verification
local macros = require("configs.openfoam-macros")

-- Test macro argument normalization.

local normalization_cases = {
    {
        input = "a*b",
        expected = "a*b",
    },
    {
        input = "a  *  b",
        expected = "a * b",
    },
    {
        input = "  a*b  ",
        expected = "a*b",
    },
    {
        input = "\n    a *\n    b\n",
        expected = "a * b",
    },
    {
        input = "a,b",
        expected = "a,b",
    },
    {
        input = "a,    b",
        expected = "a, b",
    },
    {
        input = '"a   b"',
        expected = '"a   b"',
    },
    {
        input = 'a  +  "b   c"',
        expected = 'a + "b   c"',
    },
    {
        input = "a/* comment */b",
        expected = "a b",
    },
    {
        input = "a /* comment */ b",
        expected = "a b",
    },
    {
        input = "/* comment */ a",
        expected = "a",
    },
    {
        input = "a /* comment */",
        expected = "a",
    },
    {
        input = "/* comment */",
        expected = "",
    },
    {
        input = "",
        expected = "",
    },
    {
        input = " \n\t ",
        expected = "",
    },
    {
        input = "' '",
        expected = "' '",
    },
    {
        input = "2022-05, replacement",
        expected = "2022-05, replacement",
    },
}

for i, case in ipairs(normalization_cases) do
    local normalized, reason = macros.normalize_arguments(case.input)

    assert(normalized ~= nil, "Macro normalization failed:\n" .. tostring(reason))

    assert(
        normalized == case.expected,
        string.format(
            "Macro normalization case %d failed" .. "\nExpected: %q" .. "\nActual:   %q",
            i,
            case.expected,
            normalized
        )
    )

    -- Verify normalization idempotence.
    assert(macros.normalize_arguments(normalized) == normalized, "Macro normalization is not idempotent")
end

print("Macro argument normalization tests passed")

-- Test macro argument verification.

local function expect_macro_valid(original, formatted)
    local valid, reason = macros.verify(original, formatted)

    assert(valid, "Valid macro formatting rejected:\n" .. tostring(reason))
end

local function expect_macro_invalid(original, formatted)
    local valid, reason = macros.verify(original, formatted)

    assert(not valid, "Unsafe macro formatting accepted:\n" .. formatted)

    assert(reason ~= nil, "Macro rejection did not report a reason")
end

-- Accept identical source.

expect_macro_valid("STRINGIFY(a*b);\n", "STRINGIFY(a*b);\n")

-- Accept leading and trailing whitespace.

expect_macro_valid("STRINGIFY( a*b );\n", "STRINGIFY(a*b);\n")

-- Accept different amounts of whitespace.

expect_macro_valid("STRINGIFY(a * b);\n", "STRINGIFY(a   *   b);\n")

-- Accept newlines replacing existing whitespace.

expect_macro_valid("STRINGIFY(a * b);\n", "STRINGIFY(\n    a *\n    b\n);\n")

-- Accept multiline macro formatting when
-- the normalized argument text is preserved.

expect_macro_valid(
    "addToRunTimeSelectionTable" .. "(baseType, derivedType, dictionary);\n",
    "addToRunTimeSelectionTable\n" .. "(\n" .. "    baseType,\n" .. "    derivedType,\n" .. "    dictionary\n" .. ");\n"
)

-- Reject inserted whitespace.

expect_macro_invalid("STRINGIFY(a*b);\n", "STRINGIFY(a * b);\n")

-- Reject removed whitespace.

expect_macro_invalid("STRINGIFY(a * b);\n", "STRINGIFY(a*b);\n")

-- Reject changed string literal contents.

expect_macro_invalid('STRINGIFY("a b");\n', 'STRINGIFY("a  b");\n')

-- Reject whitespace changes around commas
-- because the macro could be variadic.

expect_macro_invalid("STRINGIFY(a,b);\n", "STRINGIFY(a, b);\n")

-- Reject changes within nested function calls.

expect_macro_invalid("STRINGIFY(calculate(a,b));\n", "STRINGIFY(calculate(a, b));\n")

-- Reject the OpenFOAM deprecation date change.

expect_macro_invalid("FOAM_DEPRECATED_FOR(2022-05, replacement)\n", "FOAM_DEPRECATED_FOR(2022 - 05, replacement)\n")

-- Accept unrelated ordinary function formatting.

expect_macro_valid("scalar value = calculate(a*b);\n", "scalar value = calculate(a * b);\n")

-- Protect locally defined macros.

expect_macro_invalid(
    "#define LOCAL_STRINGIFY(x) #x\n" .. "LOCAL_STRINGIFY(a*b);\n",
    "#define LOCAL_STRINGIFY(x) #x\n" .. "LOCAL_STRINGIFY(a * b);\n"
)

-- Protect nested macro invocations.

expect_macro_invalid("STRINGIFY(STRINGIFY(a*b));\n", "STRINGIFY(STRINGIFY(a * b));\n")

-- Reject removed macro invocations.

expect_macro_invalid("STRINGIFY(a*b);\n", "calculate(a*b);\n")

-- Reject added macro invocations.

expect_macro_invalid("calculate(a*b);\n", "STRINGIFY(a*b);\n")

print("Macro argument verification tests passed")
