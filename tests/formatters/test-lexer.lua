-- OpenFOAM formatter tests: lexer
local formatter = require("configs.openfoam-format")
local lexer = require("configs.openfoam-lexer")

-- Test token preservation.

local token_cases = {
    {
        name = "Multiplication spacing",
        before = "scalar a = b * c;",
        after = "scalar a = b*c;",
        expected = true,
    },
    {
        name = "Division spacing",
        before = "scalar a = b / c;",
        after = "scalar a = b/c;",
        expected = true,
    },
    {
        name = "Changed arithmetic operator",
        before = "scalar a = b*c;",
        after = "scalar a = b/c;",
        expected = false,
    },
    {
        name = "Accidental comment delimiter",
        before = "scalar a = b / *ptr;",
        after = "scalar a = b/*ptr;",
        expected = false,
    },
    {
        name = "Changed string literal",
        before = 'Info<< "Hello world";',
        after = 'Info<< "Helloworld";',
        expected = false,
    },
    {
        name = "Changed comment",
        before = "// Original comment\nscalar a;",
        after = "// Modified comment\nscalar a;",
        expected = false,
    },
    {
        name = "Changed identifier",
        before = "scalar alpha = 1;",
        after = "scalar beta = 1;",
        expected = false,
    },
    {
        name = "Removed semicolon",
        before = "scalar a = 1;",
        after = "scalar a = 1",
        expected = false,
    },
    {
        name = "Stream continuation",
        before = [[
Info<< "End\n"
     << endl;
]],
        after = [[
Info<< "End\n" << endl;
]],
        expected = true,
    },
    {
        name = "Multiline constructor",
        before = [[
volScalarField p(
    mesh,
    value
);
]],
        after = [[
volScalarField p
(
    mesh,
    value
);
]],
        expected = true,
    },
    {
        name = "Embedded include indentation",
        before = [[
int main()
{
#include "createFields.H"
}
]],
        after = [[
int main()
{
    #include "createFields.H"
}
]],
        expected = true,
    },
    {
        name = "Finite-volume equation",
        before = [[
fvScalarMatrix pEqn
(
    fvm::laplacian(rAU, p)
    == fvc::div(phi)
);
]],
        after = [[
fvScalarMatrix pEqn
(
    fvm::laplacian(rAU, p)
 ==
    fvc::div(phi)
);
]],
        expected = true,
    },
    {
        name = "Accidental line comment",
        before = "a / /b;",
        after = "a//b;",
        expected = false,
    },
    {
        name = "Accidental increment operator",
        before = "a + +b;",
        after = "a++b;",
        expected = false,
    },
    {
        name = "Accidental decrement operator",
        before = "a - -b;",
        after = "a--b;",
        expected = false,
    },
    {
        name = "Accidental logical AND",
        before = "a & &b;",
        after = "a&&b;",
        expected = false,
    },
    {
        name = "Accidental shift operator",
        before = "a > > b;",
        after = "a >> b;",
        expected = false,
    },
    {
        name = "Scientific notation",
        before = "scalar a = 1.0e-5 * b;",
        after = "scalar a = 1.0e-5*b;",
        expected = true,
    },
    {
        name = "Hexadecimal floating-point literal",
        before = "scalar a = 0x1.2p-3 * b;",
        after = "scalar a = 0x1.2p-3*b;",
        expected = true,
    },
    {
        name = "Digit separator",
        before = "label n = 1'000 * m;",
        after = "label n = 1'000*m;",
        expected = true,
    },
    {
        name = "Comment delimiter inside string",
        before = 'Info << "/* This is not a comment";',
        after = 'Info<< "/* This is not a comment";',
        expected = true,
    },
    {
        name = "Comment delimiter inside comment",
        before = "// /* comment\nscalar a = b * c;",
        after = "// /* comment\nscalar a = b*c;",
        expected = true,
    },
}

for _, case in ipairs(token_cases) do
    local valid, reason = formatter.verify_tokens(case.before, case.after)

    assert(valid == case.expected, "Token verification failed: " .. case.name .. "\n" .. tostring(reason))
end

print("Token preservation tests passed")

-- Test lexical token position mapping.

local mapping_original = [[
class Example
{
public:

    // Member Functions

        // Evaluation

            void evaluate();
};
]]

local mapping_formatted = [[
class Example
{
public:

    // Member Functions

    // Evaluation

    void evaluate();
};
]]

local mapping, mapping_error = lexer.map_tokens(mapping_original, mapping_formatted)

assert(mapping, "Token mapping failed: " .. tostring(mapping_error))

local found_member = false
local found_comment = false

for _, entry in ipairs(mapping) do
    local original = entry.original
    local formatted = entry.formatted

    assert(original.text == formatted.text, "Mapped tokens differ")

    if original.text == "void" then
        assert(original.col == 12)
        assert(formatted.col == 4)

        found_member = true
    end

    if original.text == "// Evaluation" then
        assert(original.col == 8)
        assert(formatted.col == 4)

        found_comment = true
    end
end

assert(found_member, "Member token not found")
assert(found_comment, "Comment token not found")

-- Test mapping across different line layouts.
local multiline_mapping = assert(lexer.map_tokens("scalar a = b*c;\n", "scalar a =\n    b*c;\n"))

local found_b = false

for _, entry in ipairs(multiline_mapping) do
    if entry.original.text == "b" then
        assert(entry.original.row == 0)
        assert(entry.original.col == 11)

        assert(entry.formatted.row == 1)
        assert(entry.formatted.col == 4)

        found_b = true
    end
end

assert(found_b, "Multiline token not found")

-- Reject mappings between different tokens.
local invalid_mapping = lexer.map_tokens("scalar a = b*c;", "scalar a = b/c;")

assert(invalid_mapping == nil, "Invalid token mapping was accepted")

print("Token position mapping tests passed")

-- Verify detection of all standard C++ raw
-- string literal prefixes.

local raw_string_cases = {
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

for _, source in ipairs(raw_string_cases) do
    local tokens, reason = lexer.get_positioned_tokens(source)

    assert(tokens == nil, "Raw string literal incorrectly accepted:\n" .. source)

    assert(reason == "Unsupported raw string literal", "Unexpected lexical rejection:\n" .. tostring(reason))
end

print("Raw string literal prefix tests passed")

-- Ordinary strings and comments containing R"
-- must not be interpreted as raw string literals.

local ordinary_string_cases = {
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
    [=[const char* text = "R\"(Hello)\"";]=],
}

for _, source in ipairs(ordinary_string_cases) do
    local tokens, reason = lexer.get_positioned_tokens(source)

    assert(tokens ~= nil, "Ordinary source incorrectly rejected:\n" .. source .. "\n" .. tostring(reason))
end

print("Raw string false-positive tests passed")

-- ============================================================
-- Token comparison and mapping reuse
-- ============================================================

local reuse_original = "scalar a=b*c;\n"
local reuse_formatted = "scalar a = b * c;\n"
local reuse_invalid = "scalar a = b / c;\n"

local reuse_before = assert(lexer.get_positioned_tokens(reuse_original))

local reuse_after = assert(lexer.get_positioned_tokens(reuse_formatted))

local reuse_changed = assert(lexer.get_positioned_tokens(reuse_invalid))

-- Equivalent positioned token sequences.
assert(lexer.compare_tokens(reuse_before, reuse_after), "Equivalent token sequences were rejected")

-- Different positioned token sequences.
local reuse_valid, reuse_reason = lexer.compare_tokens(reuse_before, reuse_changed)

assert(not reuse_valid and reuse_reason, "Different token sequences were accepted")

print("Direct token comparison tests passed")

-- ============================================================
-- Verify that map_tokens performs only two lexical analyses.
-- ============================================================

local saved_positioned_tokens = lexer.get_positioned_tokens

local positioned_token_calls = 0

lexer.get_positioned_tokens = function(...)
    positioned_token_calls = positioned_token_calls + 1

    return saved_positioned_tokens(...)
end

local reuse_ok, reuse_mapping, reuse_error = pcall(lexer.map_tokens, reuse_original, reuse_formatted)

-- Always restore the original function.
lexer.get_positioned_tokens = saved_positioned_tokens

assert(reuse_ok, "Token mapping raised an error:\n" .. tostring(reuse_mapping))

assert(reuse_mapping ~= nil, tostring(reuse_error))

assert(positioned_token_calls == 2, "Expected two lexical analyses, obtained " .. positioned_token_calls)

assert(#reuse_mapping == #reuse_before, "Unexpected token mapping size")

-- Confirm that mapping positions remain correct.
for i, entry in ipairs(reuse_mapping) do
    assert(vim.deep_equal(entry.original, reuse_before[i]), "Incorrect original token mapping at index " .. i)

    assert(vim.deep_equal(entry.formatted, reuse_after[i]), "Incorrect formatted token mapping at index " .. i)
end

print("Token mapping reuse tests passed")

-- ============================================================
-- Ensure invalid mappings remain rejected.
-- ============================================================

local invalid_mapping, invalid_reason = lexer.map_tokens(reuse_original, reuse_invalid)

assert(invalid_mapping == nil and invalid_reason, "Invalid lexical mapping was accepted")

-- Verify source-specific lexical diagnostics.

local malformed_literal = 'const char* s = "Hello'

local original_mapping, original_error = lexer.map_tokens(malformed_literal, reuse_formatted)

assert(
    original_mapping == nil and original_error and original_error:find("Original source:", 1, true),
    "Original source lexical error was not preserved"
)

local formatted_mapping, formatted_error = lexer.map_tokens(reuse_original, malformed_literal)

assert(
    formatted_mapping == nil and formatted_error and formatted_error:find("Formatted source:", 1, true),
    "Formatted source lexical error was not preserved"
)

print("Token mapping safety tests passed")


-- ============================================================
-- Trailing whitespace in single-line comments
-- ============================================================

do
    local lexer = require("configs.openfoam-lexer")

    local equivalent_cases = {
        {
            "// required \n",
            "// required\n",
        },
        {
            "// required\t\n",
            "// required\n",
        },
        {
            "// required \t  \n",
            "// required\n",
        },
        {
            "int n = 0; // Initial value  \n",
            "int n = 0; // Initial value\n",
        },
        {
            "// Comment with  internal spaces  \n",
            "// Comment with  internal spaces\n",
        },
    }

    for i, case in ipairs(equivalent_cases) do
        local valid, reason = lexer.verify(case[1], case[2])

        assert(
            valid,
            "Equivalent comment case " .. i
                .. " rejected: " .. tostring(reason)
        )

        assert(
            lexer.verify(case[2], case[1]),
            "Comment equivalence is not symmetric"
        )
    end

    print("Trailing comment whitespace tests passed")

    -- Significant comment and literal differences.

    local different_cases = {
        {
            "// Internal  whitespace\n",
            "// Internal whitespace\n",
        },
        {
            "// Original comment\n",
            "// Modified comment\n",
        },
        {
            "/* Comment  */\n",
            "/* Comment */\n",
        },
        {
            'const char* s = "text  ";\n',
            'const char* s = "text";\n',
        },
        {
            "// Continuation \\ \n",
            "// Continuation \\\n",
        },
        {
            "// Continuation \\\t\n",
            "// Continuation \\\n",
        },
    }

    for i, case in ipairs(different_cases) do
        assert(
            not lexer.verify(case[1], case[2]),
            "Unsafe comment case " .. i .. " accepted"
        )

        assert(
            not lexer.verify(case[2], case[1]),
            "Unsafe reverse comment case " .. i .. " accepted"
        )
    end

    print("Comment whitespace safety tests passed")

    -- Verify that token mapping retains original token content
    -- and byte positions despite normalized comparison.

    local original = "// Comment  \nint value;\n"
    local formatted = "// Comment\nint value;\n"

    local mapping, reason =
        lexer.map_tokens(original, formatted)

    assert(mapping, tostring(reason))

    assert(#mapping == 4, "Unexpected token mapping count")

    assert(mapping[1].original.text == "// Comment  ")
    assert(mapping[1].formatted.text == "// Comment")

    assert(mapping[2].original.text == "int")
    assert(mapping[2].formatted.text == "int")

    assert(
        mapping[2].original.start_byte
            == mapping[2].formatted.start_byte + 2,
        "Incorrect byte position mapping"
    )

    print("Comment whitespace token mapping tests passed")
end
