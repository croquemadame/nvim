-- OpenFOAM formatter tests: preprocessor
local formatter = require("configs.openfoam-format")

-- Test preprocessor directive extraction.

local preprocessor_input = [[
#ifndef Example_H
#define Example_H

#include "fvCFD.H"
#include <iostream>

#define MULTIPLY(x) (2*x)
#define VALUE 10
#define STRINGIFY(x) #x

#if VALUE > 5
int a;
#elif VALUE == 5
int b;
#else
int c;
#endif

#ifdef DEBUG
int debug;
#endif

#undef VALUE
#pragma once

void test()
{
    #include "createFields.H"

    // #define FAKE 1

    /*
    #define FAKE 2
    */

    const char* message = "#define FAKE 3";
}

#endif
]]

local expected_directives = {
    "#ifndef Example_H",
    "#define Example_H",
    '#include "fvCFD.H"',
    "#include <iostream>",
    "#define MULTIPLY(x) (2*x)",
    "#define VALUE 10",
    "#define STRINGIFY(x) #x",
    "#if VALUE > 5",
    "#elif VALUE == 5",
    "#else",
    "#endif",
    "#ifdef DEBUG",
    "#endif",
    "#undef VALUE",
    "#pragma once",
    '#include "createFields.H"',
    "#endif",
}

local directives = formatter.get_preprocessor_directives(preprocessor_input)

assert(#directives == #expected_directives, "Incorrect number of preprocessor directives: " .. tostring(#directives))

for i, expected in ipairs(expected_directives) do
    assert(
        directives[i].text == expected,
        "Incorrect directive " .. i .. "\nExpected: " .. expected .. "\nActual:   " .. directives[i].text
    )
end

print("Preprocessor directive extraction tests passed")

-- Test preprocessor directive verification.

local function expect_preprocessor_valid(original, formatted)
    local valid, reason = formatter.verify_preprocessor_directives(original, formatted)

    assert(valid, "Valid preprocessor formatting rejected:\n" .. tostring(reason))
end

local function expect_preprocessor_invalid(original, formatted)
    local valid, reason = formatter.verify_preprocessor_directives(original, formatted)

    assert(not valid, "Unsafe preprocessor formatting accepted:\n" .. formatted)

    assert(reason ~= nil, "Preprocessor rejection did not report a reason")
end

-- Preserve identical directives.

expect_preprocessor_valid(preprocessor_input, preprocessor_input)

-- Allow indentation changes.

expect_preprocessor_valid('#include "createFields.H"\n', '    #include "createFields.H"\n')

expect_preprocessor_valid("#define VALUE 10\n", "    #define VALUE 10\n")

-- Allow changes in unrelated C++ formatting.

expect_preprocessor_valid("#define VALUE 10\nint a=VALUE;\n", "#define VALUE 10\n\nint a = VALUE;\n")

-- Reject function-like to object-like conversion.

expect_preprocessor_invalid("#define MULTIPLY(x) (2*x)\n", "#define MULTIPLY (x) (2*x)\n")

-- Reject macro replacement text changes.

expect_preprocessor_invalid("#define MULTIPLY(x) (2*x)\n", "#define MULTIPLY(x) (2 * x)\n")

-- Reject changes to conditional directives.

expect_preprocessor_invalid("#if VALUE > 5\nint a;\n#endif\n", "#if VALUE>5\nint a;\n#endif\n")

-- Reject merging a directive with ordinary code.

expect_preprocessor_invalid("#define N 10\nint value;\n", "#define N 10 int value;\n")

-- Reject removed directives.

expect_preprocessor_invalid("#define N 10\n#undef N\n", "#define N 10\n")

-- Reject added directives.

expect_preprocessor_invalid("#define N 10\n", "#define N 10\n#undef N\n")

-- Reject reordered directives.

expect_preprocessor_invalid("#define A 1\n#define B 2\n", "#define B 2\n#define A 1\n")

-- Reject changes to include paths.

expect_preprocessor_invalid('#include "fvCFD.H"\n', '#include "fvMesh.H"\n')

-- Reject changes to directive comments.

expect_preprocessor_invalid("#define N 10 // comment\n", "#define N 10 // changed comment\n")

print("Preprocessor directive verification tests passed")

-- Test mandatory preprocessor verification
-- through the complete formatting pipeline.

local preprocessor_safety_input = [[
#define MULTIPLY(x) (2*x)

void test()
{
    scalar value = MULTIPLY(5);
}
]]

local preprocessor_unsafe_output = [[
#define MULTIPLY (x) (2*x)

void test()
{
    scalar value = MULTIPLY(5);
}
]]

-- Confirm that ordinary lexical verification
-- cannot detect this semantic change.

local lexical_valid, lexical_reason = formatter.verify_tokens(preprocessor_safety_input, preprocessor_unsafe_output)

assert(lexical_valid, "Expected identical lexical tokens:\n" .. tostring(lexical_reason))

-- Temporarily replace clang-format with a
-- deliberately unsafe transformation.

local saved_clang_format = formatter.run_clang_format

formatter.run_clang_format = function()
    return preprocessor_unsafe_output
end

local preprocessor_ok, preprocessor_output, preprocessor_error =
    pcall(formatter.format, preprocessor_safety_input, "preprocessor-safety-test.C")

-- Always restore the original function.

formatter.run_clang_format = saved_clang_format

assert(preprocessor_ok, "Preprocessor safety test raised an error:\n" .. tostring(preprocessor_output))

assert(preprocessor_output == preprocessor_safety_input, "Unsafe preprocessor formatting was not rejected")

assert(preprocessor_error ~= nil, "Preprocessor rejection did not report a reason")

assert(
    tostring(preprocessor_error):find("Preprocessor directive", 1, true),
    "Formatting was rejected for an unexpected reason:\n" .. tostring(preprocessor_error)
)

print("Preprocessor safety pipeline tests passed")

-- ============================================================
-- Preprocessor marker whitespace normalization
-- ============================================================

local equivalent_directives = {
    {
        '#   include "Example.H"\n',
        '#include "Example.H"\n',
    },
    {
        "#   ifdef NoRepository\n#endif\n",
        "#ifdef NoRepository\n#endif\n",
    },
    {
        "#   define MULTIPLY(x) (2*x)\n",
        "#define MULTIPLY(x) (2*x)\n",
    },
    {
        '#\tinclude "Example.H"\n',
        '#include "Example.H"\n',
    },
    {
        '#include "Example.H"\n',
        '#   include "Example.H"\n',
    },
    {
        "#ifdef NoRepository\n" .. '#   include "kOmegaSSTDDES.C"\n' .. "#endif\n",

        "#ifdef NoRepository\n" .. '#include "kOmegaSSTDDES.C"\n' .. "#endif\n",
    },
}

for i, case in ipairs(equivalent_directives) do
    local valid, reason = formatter.verify_preprocessor_directives(case[1], case[2])

    assert(valid, "Equivalent directive test " .. i .. " incorrectly rejected:\n" .. tostring(reason))
end

print("Preprocessor marker whitespace tests passed")

-- ============================================================
-- Ensure significant directive content remains protected
-- ============================================================

local different_directives = {
    {
        "#   define MULTIPLY(x) (2*x)\n",
        "#define MULTIPLY (x) (2*x)\n",
    },
    {
        "#   define MULTIPLY(x) (2*x)\n",
        "#define MULTIPLY(x) (2 * x)\n",
    },
    {
        '#   include "Example.H"\n',
        '#include "Other.H"\n',
    },
    {
        "#   if A && B\n#endif\n",
        "#if A || B\n#endif\n",
    },
    {
        "#define VALUE 10\n",
        "#define VALUE 20\n",
    },
    {
        "#ifdef NoRepository\n#endif\n",
        "#ifndef NoRepository\n#endif\n",
    },
}

for i, case in ipairs(different_directives) do
    local valid, reason = formatter.verify_preprocessor_directives(case[1], case[2])

    assert(not valid, "Different directive test " .. i .. " incorrectly accepted")

    assert(reason ~= nil, "Preprocessor rejection did not report a reason")
end

print("Preprocessor normalization safety tests passed")


-- ============================================================
-- Insignificant preprocessor whitespace
-- ============================================================

local whitespace_equivalent_directives = {
    {
        '#include "IOobject.H"     // Comment\n',
        '#include "IOobject.H" // Comment\n',
    },
    {
        "#include <utility>  // For std::move\n",
        "#include <utility> // For std::move\n",
    },
    {
        "#undef  SIGFPE\n",
        "#undef SIGFPE\n",
    },
    {
        '#define EXT_SO  "dylib"\n',
        '#define EXT_SO "dylib"\n',
    },
    {
        "#define F(x)    (x)\n",
        "#define F(x) (x)\n",
    },
    {
        "#define CAT_(a, b) a ## b\n",
        "#define CAT_(a, b) a##b\n",
    },
    {
        "#define CAT3(x,s,y) x ## s ## y\n",
        "#define CAT3(x,s,y) x##s##y\n",
    },
    {
        "#if 0  // Comment\n#endif\n",
        "#if 0 // Comment\n#endif\n",
    },
    {
        "#ifdef  DEBUG\n#endif\n",
        "#ifdef DEBUG\n#endif\n",
    },
    {
        "#if A\n#else  /* Comment */\n#endif\n",
        "#if A\n#else /* Comment */\n#endif\n",
    },
}

for _, case in ipairs(whitespace_equivalent_directives) do
    expect_preprocessor_valid(case[1], case[2])
    expect_preprocessor_valid(case[2], case[1])
end

print("Preprocessor insignificant whitespace tests passed")

-- ============================================================
-- Significant preprocessor whitespace
-- ============================================================

local whitespace_different_directives = {
    {
        "#define F(x) (x)\n",
        "#define F (x) (x)\n",
    },
    {
        "#define F(x) (2*x)\n",
        "#define F(x) (2 * x)\n",
    },
    {
        '#define MESSAGE "a  b"\n',
        '#define MESSAGE "a b"\n',
    },
    {
        "#include <my  header.H>\n",
        "#include <my header.H>\n",
    },
    {
        '#include "my  header.H"\n',
        '#include "my header.H"\n',
    },
    {
        "#define N 10 // a  b\n",
        "#define N 10 // a b\n",
    },
    {
        "#define N 10 /* a  b */\n",
        "#define N 10 /* a b */\n",
    },
    {
        "#define CAT(a,b) a ## b\n",
        "#define CAT(a,b) a # # b\n",
    },
    {
        "#define N 1 0\n",
        "#define N 10\n",
    },
    {
        "#if VALUE > 5\n#endif\n",
        "#if VALUE>5\n#endif\n",
    },
    {
        "#define S(x) #x\n",
        "#define S(x) # x\n",
    },
    {
        "#pragma  once\n",
        "#pragma once\n",
    },
    {
        "#include  HEADER\n",
        "#include HEADER\n",
    },
}

for _, case in ipairs(whitespace_different_directives) do
    expect_preprocessor_invalid(case[1], case[2])
    expect_preprocessor_invalid(case[2], case[1])
end

print("Preprocessor significant whitespace tests passed")
