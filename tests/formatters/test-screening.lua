local formatter = require("configs.openfoam-format")

-- ============================================================
-- Unsupported-construct screening
-- ============================================================

local screening_cases = {
    {
        name = "Empty source",
        source = "",
        expected = "Empty or whitespace-only source",
    },
    {
        name = "Whitespace-only source",
        source = " \n\t\n",
        expected = "Empty or whitespace-only source",
    },
    {
        name = "Protected formatting",
        source = [[
// clang-format off
scalar   a=b*c;
// clang-format on
]],
        expected = "Protected clang-format region",
    },
    {
        name = "Multiline macro",
        source = [=[
#define MULTIPLY(x) \
    (2*x)
]=],
        expected = "Preprocessor line continuation",
    },
    {
        name = "Continued line comment",
        source = [=[
// Continued comment \
scalar a = 10;
]=],
        expected = "Preprocessor line continuation",
    },
    {
        name = "OpenFOAM copyright banner",
        source = [=[
/*---------------------------------------------------------------------------*\
  =========                 |
  \\      /  F ield         | OpenFOAM
   \\    /   O peration     |
    \\  /    A nd           |
     \\/     M anipulation  |
\*---------------------------------------------------------------------------*/

scalar a = b*c;
]=],
        expected = nil,
    },
    {
        name = "Ordinary C++ source",
        source = "scalar a=b*c;\n",
        expected = nil,
    },
    {
        name = "Escaped newline",
        source = [=[
Info<< "Hello\n" << endl;
]=],
        expected = nil,
    },
}

for _, case in ipairs(screening_cases) do
    local reason = formatter.get_skip_reason(case.source)

    assert(
        reason == case.expected,
        "Screening test failed: "
            .. case.name
            .. "\nExpected: "
            .. tostring(case.expected)
            .. "\nActual:   "
            .. tostring(reason)
    )
end

print("Unsupported-construct screening tests passed")

-- ============================================================
-- Raw string literal screening
-- ============================================================

local raw_strings = {
    [=[R"(Hello)"]=],
    [=[R"tag(Hello)tag"]=],
    [=[u8R"(Hello)"]=],
    [=[uR"(Hello)"]=],
    [=[UR"(Hello)"]=],
    [=[LR"(Hello)"]=],
    [=[R"(Hello "world")"]=],
    [=[R"(First line
Second line)"]=],
}

for _, source in ipairs(raw_strings) do
    assert(
        formatter.get_skip_reason(source) == "Unsupported raw string literal",
        "Raw string was not screened:\n" .. source
    )
end

print("Raw string screening prefix tests passed")

-- ============================================================
-- Raw string false positives
-- ============================================================

local ordinary_strings = {
    [=[word name("R");]=],
    [=[TypeName("LRR");]=],
    [=[dict.get<scalar>("CR");]=],
    [=[dict.get<scalar>("CwR");]=],
    [=[const char* text = "u8R";]=],
    [=[const char* text = "LR";]=],
    [=[const char* text = "UR";]=],
    [=[const char* text = "uR";]=],
    [=[// Example R"]=],
    [=[/* Example R" */]=],
    [=[const char* text = "Example R\"";]=],
}

for _, source in ipairs(ordinary_strings) do
    assert(formatter.get_skip_reason(source) == nil, "False-positive raw string screening:\n" .. source)
end

print("Raw string screening false-positive tests passed")

-- ============================================================
-- Lexical screening failure
-- ============================================================

local malformed_source = [=[
// Example R"
const char* text = "R
]=]

local reason = formatter.get_skip_reason(malformed_source)

assert(reason and reason:find("Lexical screening failed:", 1, true), "Lexical screening failure was not handled")

print("Raw string screening failure tests passed")

-- ============================================================
-- Mandatory screening before clang-format
-- ============================================================

local saved_clang_format = formatter.run_clang_format
local clang_format_calls = 0

formatter.run_clang_format = function()
    clang_format_calls = clang_format_calls + 1
    error("Skipped source reached clang-format")
end

local ok, err = pcall(function()
    for _, case in ipairs(screening_cases) do
        if case.expected then
            local output, format_error = formatter.format(case.source, "screening-test.C")

            assert(output == case.source, "Skipped source was modified: " .. case.name)

            assert(format_error == nil, "Skipped source reported an error: " .. case.name)
        end
    end

    for _, source in ipairs(raw_strings) do
        local output, format_error = formatter.format(source, "raw-string-test.C")

        assert(output == source, "Raw string source was modified")

        assert(format_error == nil, "Skipped raw string reported an error")
    end
end)

-- Always restore the original function.
formatter.run_clang_format = saved_clang_format

assert(ok, tostring(err))

assert(clang_format_calls == 0, "Skipped source reached clang-format")

print("Mandatory screening pipeline tests passed")

-- ============================================================
-- Ordinary string formatting and idempotence
-- ============================================================

local raw_screening_input = [[
void test()
{
    TypeName("LRR");
    scalar value=a+b;
}
]]

local output, format_error = formatter.format(raw_screening_input, "raw-screening-test.C")

assert(format_error == nil, tostring(format_error))

assert(output:find("scalar value = a + b;", 1, true), "Ordinary string prevented formatting")

local valid, verification_error = formatter.verify_tokens(raw_screening_input, output)

assert(valid, tostring(verification_error))

local second, second_error = formatter.format(output, "raw-screening-test.C")

assert(second_error == nil, tostring(second_error))

assert(second == output, "Formatting is not idempotent")

print("Raw string screening pipeline tests passed")
