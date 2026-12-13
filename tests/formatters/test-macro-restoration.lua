-- OpenFOAM formatter tests: macro-restoration
local formatter = require("configs.openfoam-format")
local macros = require("configs.openfoam-macros")

-- Test mandatory macro argument verification
-- through the complete formatting pipeline.

local macro_safety_input = [[
void test()
{
    const char* text = STRINGIFY(a*b);
}
]]

local macro_unsafe_output = [[
void test()
{
    const char* text = STRINGIFY(a * b);
}
]]

-- Confirm that lexical verification alone
-- cannot detect this change.

local macro_lexical_valid, macro_lexical_error = formatter.verify_tokens(macro_safety_input, macro_unsafe_output)

assert(macro_lexical_valid, "Expected identical lexical tokens:\n" .. tostring(macro_lexical_error))

-- Confirm that preprocessor directive
-- verification cannot detect it either.

local macro_preprocessor_valid, macro_preprocessor_error =
    formatter.verify_preprocessor_directives(macro_safety_input, macro_unsafe_output)

assert(
    macro_preprocessor_valid,
    "Unexpected preprocessor verification failure:\n" .. tostring(macro_preprocessor_error)
)

-- Temporarily introduce an unsafe transformation
-- at the final stylistic formatting stage.

local saved_operand_formatter = formatter.format_equation_operands

formatter.format_equation_operands = function(source)
    local output = source:gsub("STRINGIFY%(%s*a%s*%*%s*b%s*%)", "STRINGIFY(a * b)")

    return output
end

local macro_safety_ok, macro_safety_output, macro_safety_error =
    pcall(formatter.format, macro_safety_input, "macro-safety-test.C")

-- Always restore the original function.

formatter.format_equation_operands = saved_operand_formatter

assert(macro_safety_ok, "Macro restoration test raised an error:\n" .. tostring(macro_safety_output))

assert(
    macro_safety_output == macro_safety_input,
    "Original macro arguments were not restored:\n" .. macro_safety_output
)

assert(macro_safety_error == nil, "Macro restoration unexpectedly failed:\n" .. tostring(macro_safety_error))

local restored_macro_valid, restored_macro_error = macros.verify(macro_safety_input, macro_safety_output)

assert(restored_macro_valid, "Restored macro arguments failed verification:\n" .. tostring(restored_macro_error))

print("Macro restoration pipeline tests passed")

-- Test macro argument restoration.

local restoration_cases = {
    {
        original = "STRINGIFY(a*b);\n",

        formatted = "STRINGIFY(a * b);\n",

        expected = "STRINGIFY(a*b);\n",
    },
    {
        original = "STRINGIFY(a * b);\n",

        formatted = "STRINGIFY(a*b);\n",

        expected = "STRINGIFY(a * b);\n",
    },
    {
        original = "FOAM_DEPRECATED_FOR(2022-05, replacement)\n",

        formatted = "FOAM_DEPRECATED_FOR(2022 - 05, replacement)\n",

        expected = "FOAM_DEPRECATED_FOR(2022-05, replacement)\n",
    },
    {
        -- Preserve harmless whitespace changes.
        original = "STRINGIFY(a * b);\n",

        formatted = "STRINGIFY(a   *   b);\n",

        expected = "STRINGIFY(a   *   b);\n",
    },
    {
        -- Restore nested macro arguments.
        original = "STRINGIFY(STRINGIFY(a*b));\n",

        formatted = "STRINGIFY(STRINGIFY(a * b));\n",

        expected = "STRINGIFY(STRINGIFY(a*b));\n",
    },
    {
        -- Restore multiple independent invocations.
        original = "STRINGIFY(a*b);\n" .. "STRINGIFY(c*d);\n",

        formatted = "STRINGIFY(a * b);\n" .. "STRINGIFY(c * d);\n",

        expected = "STRINGIFY(a*b);\n" .. "STRINGIFY(c*d);\n",
    },
    {
        -- Preserve formatting outside the macro.
        original = "scalar value=a+b;\n" .. "STRINGIFY(a*b);\n",

        formatted = "scalar value = a + b;\n" .. "STRINGIFY(a * b);\n",

        expected = "scalar value = a + b;\n" .. "STRINGIFY(a*b);\n",
    },
    {
        -- Preserve multiline macro layout
        -- when stringification is unchanged.
        original = "addToRunTimeSelectionTable" .. "(baseType, derivedType, dictionary);\n",

        formatted = "addToRunTimeSelectionTable\n"
            .. "(\n"
            .. "    baseType,\n"
            .. "    derivedType,\n"
            .. "    dictionary\n"
            .. ");\n",

        expected = "addToRunTimeSelectionTable\n"
            .. "(\n"
            .. "    baseType,\n"
            .. "    derivedType,\n"
            .. "    dictionary\n"
            .. ");\n",
    },
    {
        -- Restore locally defined macro arguments.
        original = "#define LOCAL_STRINGIFY(x) #x\n" .. "LOCAL_STRINGIFY(a*b);\n",

        formatted = "#define LOCAL_STRINGIFY(x) #x\n" .. "LOCAL_STRINGIFY(a * b);\n",

        expected = "#define LOCAL_STRINGIFY(x) #x\n" .. "LOCAL_STRINGIFY(a*b);\n",
    },
}

for i, case in ipairs(restoration_cases) do
    local restored, reason = macros.restore_arguments(case.original, case.formatted)

    assert(reason == nil, "Macro restoration failed:\n" .. tostring(reason))

    assert(
        restored == case.expected,
        string.format(
            "Macro restoration case %d failed" .. "\nExpected:\n%s" .. "\nActual:\n%s",
            i,
            case.expected,
            restored
        )
    )

    -- Verify lexical preservation.
    local valid, lexical_error = formatter.verify_tokens(case.original, restored)

    assert(valid, "Restoration changed lexical tokens:\n" .. tostring(lexical_error))

    -- Verify macro argument preservation.
    local macro_valid, macro_error = macros.verify(case.original, restored)

    assert(macro_valid, "Restoration failed macro verification:\n" .. tostring(macro_error))

    -- Verify restoration idempotence.
    local second, second_error = macros.restore_arguments(case.original, restored)

    assert(second == restored and second_error == nil, "Macro restoration is not idempotent")
end

print("Macro argument restoration tests passed")

-- Ensure restoration refuses lexical changes.

local unsafe_original = "STRINGIFY(a*b);\n"

local unsafe_formatted = "STRINGIFY(a/b);\n"

local unsafe_restored, restoration_error = macros.restore_arguments(unsafe_original, unsafe_formatted)

assert(unsafe_restored == unsafe_formatted, "Restoration attempted to repair changed tokens")

assert(restoration_error ~= nil, "Unsafe restoration did not report a reason")

print("Macro restoration safety tests passed")

-- Verify that the final macro guard still rejects
-- unsafe changes if restoration is ineffective.

local saved_restore_arguments = macros.restore_arguments

local saved_operand_stage = formatter.format_equation_operands

-- Simulate a restoration stage that fails
-- to repair the modified macro arguments.

macros.restore_arguments = function(original, formatted)
    return formatted
end

-- Introduce an unsafe macro whitespace change.

formatter.format_equation_operands = function(source)
    local output = source:gsub("STRINGIFY%(%s*a%s*%*%s*b%s*%)", "STRINGIFY(a * b)")

    return output
end

local final_guard_ok, final_guard_output, final_guard_error =
    pcall(formatter.format, macro_safety_input, "macro-final-guard-test.C")

-- Restore both original functions.

macros.restore_arguments = saved_restore_arguments

formatter.format_equation_operands = saved_operand_stage

assert(final_guard_ok, "Final macro guard raised an error:\n" .. tostring(final_guard_output))

assert(final_guard_output == macro_safety_input, "Final macro guard did not reject unsafe output")

assert(final_guard_error ~= nil, "Final macro guard did not report a reason")

assert(
    tostring(final_guard_error):find("Macro arguments differ", 1, true),
    "Unexpected final macro rejection reason:\n" .. tostring(final_guard_error)
)

print("Mandatory final macro guard tests passed")

-- Test OpenFOAM deprecation macro formatting.

local deprecated_input = [[
class Example
{
public:

    FOAM_DEPRECATED_FOR(2022-05, "Construct with dimensionSet")
    void oldFunction();
};
]]

local deprecated_output, deprecated_error = formatter.format(deprecated_input, "Example.H")

assert(deprecated_error == nil, "Deprecation macro formatting was rejected:\n" .. tostring(deprecated_error))

assert(
    deprecated_output:find('FOAM_DEPRECATED_FOR(2022-05, "Construct with dimensionSet")', 1, true),
    "Deprecation macro arguments were not preserved:\n" .. deprecated_output
)

-- Verify complete pipeline idempotence.

local deprecated_second, deprecated_second_error = formatter.format(deprecated_output, "Example.H")

assert(
    deprecated_second_error == nil and deprecated_second == deprecated_output,
    "Deprecation macro formatting is not idempotent:\n" .. tostring(deprecated_second_error)
)

-- Verify lexical preservation.

local deprecated_valid, deprecated_reason = formatter.verify_tokens(deprecated_input, deprecated_output)

assert(deprecated_valid, "Deprecation macro formatting changed tokens:\n" .. tostring(deprecated_reason))

print("OpenFOAM deprecation macro pipeline tests passed")
