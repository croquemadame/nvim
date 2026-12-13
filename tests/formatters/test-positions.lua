local positions = require("configs.openfoam-positions")

local function expect_valid(original, formatted)
    local valid, reason = positions.verify(original, formatted)

    assert(valid, "Valid formatting rejected:\n" .. tostring(reason))
end

local function expect_invalid(original, formatted)
    local valid, reason = positions.verify(original, formatted)

    assert(not valid, "Unsafe source-position change accepted")

    assert(reason ~= nil, "Rejection did not report a reason")
end

-- Accept identical source.

expect_valid("label line = __LINE__;\n", "label line = __LINE__;\n")

-- Accept ordinary whitespace changes.

expect_valid("label line=__LINE__;\n", "label line = __LINE__;\n")

-- Reject changes in __LINE__ position.

expect_invalid("scalar a = 1;\nlabel line = __LINE__;\n", "scalar a = 1;\n\nlabel line = __LINE__;\n")

-- Reject removed newlines.

expect_invalid("\n\nlabel line = __LINE__;\n", "\nlabel line = __LINE__;\n")

-- Accept newlines after the sensitive construct.

expect_valid("label line = __LINE__;\nscalar a = 1;\n", "label line = __LINE__;\n\nscalar a = 1;\n")

-- Protect compiler builtins.

expect_invalid("label line = __builtin_LINE();\n", "\nlabel line = __builtin_LINE();\n")

-- Protect column-sensitive builtins.

expect_invalid("label col=__builtin_COLUMN();\n", "label col = __builtin_COLUMN();\n")

expect_invalid("auto location=__builtin_source_location();\n", "auto location = __builtin_source_location();\n")

-- Protect C++ source location.

expect_invalid("auto loc=std::source_location::current();\n", "auto loc = std::source_location::current();\n")

-- Ignore occurrences inside comments.

expect_valid("// __LINE__\nscalar a=1;\n", "\n// __LINE__\nscalar a = 1;\n")

-- Ignore occurrences inside string literals.

expect_valid('const char* text="__LINE__";\n', '\nconst char* text = "__LINE__";\n')

-- Accept normal C++ formatting.

expect_valid("scalar a=b*c;\n", "scalar a = b*c;\n")

-- Protect multiple sensitive occurrences.

expect_invalid("label a = __LINE__;\nlabel b = __LINE__;\n", "label a = __LINE__;\n\nlabel b = __LINE__;\n")

print("Source-position verification tests passed")

-- Test additional source-location protection.

expect_invalid(
    "auto loc = std::source_location::current();\n",
    "auto loc = std::source_location::\n" .. "    current();\n"
)

expect_invalid("auto loc = std::source_location::current();\n", "auto loc = std::source_location:: current();\n")

print("Extended source-location tests passed")

-- Test line-control directive detection.

assert(positions.has_line_directives("#line 100\n") == true)

assert(positions.has_line_directives('    #line 100 "Example.H"\n') == true)

assert(positions.has_line_directives('# 100 "Example.H"\n') == true)

assert(positions.has_line_directives("# line 100\n") == true)

assert(positions.has_line_directives("# /* comment */ line 100\n") == true)

assert(positions.has_line_directives("%:line 100\n") == true)

-- Ignore comments and string literals.

assert(positions.has_line_directives("// #line 100\n") == false)

assert(positions.has_line_directives("/* #line 100 */\n") == false)

assert(positions.has_line_directives('const char* text = "#line 100";\n') == false)

-- Ignore unrelated directives.

assert(positions.has_line_directives("#define VALUE 100\n") == false)

assert(positions.has_line_directives('#include "fvCFD.H"\n') == false)

print("Line-control directive detection tests passed")

-- Preserve identical sources containing
-- line-control directives.

expect_valid("#line 100\nscalar a=b*c;\n", "#line 100\nscalar a=b*c;\n")

-- Reject modifications to such sources.

expect_invalid("#line 100\nscalar a=b*c;\n", "#line 100\nscalar a = b*c;\n")

expect_invalid('# 100 "Example.H"\nscalar a=b*c;\n', '# 100 "Example.H"\nscalar a = b*c;\n')

-- Reject introduced or removed directives.

expect_invalid("scalar a=b*c;\n", "#line 100\nscalar a=b*c;\n")

expect_invalid("#line 100\nscalar a=b*c;\n", "scalar a=b*c;\n")

print("Line-control directive verification tests passed")

-- Test mandatory source-position verification
-- through the complete formatting pipeline.

local formatter = require("configs.openfoam-format")

local safety_input = [[
void test()
{
    label line = __LINE__;
}
]]

local unsafe_output = [[
void test()
{

    label line = __LINE__;
}
]]

-- Confirm that the other safety mechanisms
-- cannot detect the changed source position.

assert(formatter.verify_tokens(safety_input, unsafe_output))

assert(formatter.verify_preprocessor_directives(safety_input, unsafe_output))

local macros = require("configs.openfoam-macros")

assert(macros.verify(safety_input, unsafe_output))

-- Inject an unsafe transformation after
-- the final stylistic formatting stage.

local saved_restore = macros.restore_arguments

macros.restore_arguments = function(original, formatted)
    return unsafe_output
end

local ok, output, reason = pcall(formatter.format, safety_input, "position-safety-test.C")

-- Always restore the original function.

macros.restore_arguments = saved_restore

assert(ok, "Source-position safety test raised an error:\n" .. tostring(output))

assert(output == safety_input, "Unsafe source-position change was not rejected")

assert(reason ~= nil, "Source-position rejection did not report a reason")

assert(tostring(reason):find("Source position changed", 1, true), "Unexpected rejection reason:\n" .. tostring(reason))

print("Source-position safety pipeline tests passed")

-- Confirm that formatting is accepted when
-- the sensitive source position is unchanged.

local safe_input = [[
void test()
{
    label line = __LINE__;
    scalar value=a+b;
}
]]

local safe_expected = [[
void test()
{
    label line = __LINE__;
    scalar value = a + b;
}
]]

local safe_output, safe_error = formatter.format(safe_input, "position-safe-test.C")

assert(safe_error == nil, "Safe source formatting was rejected:\n" .. tostring(safe_error))

assert(safe_output == safe_expected, "Unexpected safe formatting output:\n" .. safe_output)

assert(
    formatter.format(safe_output, "position-safe-test.C") == safe_output,
    "Source-position-safe formatting is not idempotent"
)

print("Safe source-position pipeline tests passed")

-- Verify protection of explicit line directives.

local directive_input = "#line 100\nscalar a=b*c;\n"

local directive_output, directive_error = formatter.format(directive_input, "line-directive-test.C")

assert(directive_output == directive_input, "Source containing #line was modified")

assert(directive_error ~= nil, "Line-control rejection did not report a reason")

assert(
    tostring(directive_error):find("line-control directive", 1, true),
    "Unexpected line-control rejection reason:\n" .. tostring(directive_error)
)

print("Line-control directive pipeline tests passed")
