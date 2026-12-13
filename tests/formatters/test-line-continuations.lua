-- OpenFOAM formatter tests: line-continuations
local formatter = require("configs.openfoam-format")

-- Test detection of line continuations.

local copyright_banner = [[
/*---------------------------------------------------------------------------*\
  =========                 |
  \\      /  F ield         | OpenFOAM
   \\    /   O peration     |
    \\  /    A nd           |
     \\/     M anipulation  |
\*---------------------------------------------------------------------------*/

int main()
{
    return 0;
}
]]

assert(not formatter.has_line_continuations(copyright_banner), "OpenFOAM copyright banner incorrectly rejected")

local multiline_macro = [[
#define MY_MACRO(x) \
    doSomething(x)
]]

assert(formatter.has_line_continuations(multiline_macro), "Multiline macro continuation was not detected")

assert(not formatter.has_line_continuations("scalar a = b*c;\n"), "Ordinary source incorrectly rejected")

print("Line continuation tests passed")

-- Test potentially significant continuations
-- inside single-line comments.

local continued_comment = [=[
 // This comment continues \
 scalar a = 10;
 scalar b = 20;
]=]

assert(formatter.has_line_continuations(continued_comment), "Continued line comment was not detected")

-- Test continuations inside ordinary block comments.

local continued_block_comment = [=[
/*
    An ordinary comment \
    with a continuation.
*/
scalar a = 10;
]=]

assert(formatter.has_line_continuations(continued_block_comment), "Block comment continuation was not detected")

-- Test continuations inside string literals.

local continued_string = [=[
const char* text = "Hello \
world";
]=]

assert(formatter.has_line_continuations(continued_string), "String literal continuation was not detected")

-- Test Windows line endings.

local windows_continuation = "#define MACRO(x) \\\r\n" .. "    calculate(x)\r\n"

assert(formatter.has_line_continuations(windows_continuation), "CRLF continuation was not detected")

-- Test whitespace following a backslash.

local whitespace_continuation = "#define MACRO(x) \\   \n" .. "    calculate(x)\n"

assert(formatter.has_line_continuations(whitespace_continuation), "Continuation with trailing spaces was not detected")

-- Preserve ordinary escaped characters.

local escaped_characters = [=[
Info<< "Hello\n" << endl;
const char* path = "directory\\file";
]=]

assert(not formatter.has_line_continuations(escaped_characters), "Ordinary escaped characters incorrectly detected")

-- A backslash at EOF without a newline
-- is not a backslash-newline continuation.

assert(not formatter.has_line_continuations("scalar a = 10; \\"), "Backslash at EOF incorrectly detected")

-- Do not exempt a banner-like pattern
-- appearing elsewhere in the source.

local embedded_banner = [=[
scalar a = 10;

/*---------------------------------------------------------------------------*\
    Another comment
\*---------------------------------------------------------------------------*/
]=]

assert(formatter.has_line_continuations(embedded_banner), "Embedded banner continuation incorrectly accepted")

-- Test an OpenFOAM banner followed by
-- an actual multiline macro.

assert(
    formatter.has_line_continuations(copyright_banner .. "\n" .. multiline_macro),
    "Copyright banner concealed a macro continuation"
)

print("Extended line continuation tests passed")

-- Verify that the complete pipeline preserves
-- sources containing potentially unsafe continuations.

local continuation_cases = {
    continued_comment,
    continued_block_comment,
    continued_string,
    windows_continuation,
    whitespace_continuation,
    embedded_banner,
}

for i, source in ipairs(continuation_cases) do
    local output = formatter.format(source, "continuation-test-" .. i .. ".C")

    assert(output == source, "Source containing a continuation was modified")
end

print("Line continuation safety pipeline tests passed")

-- Test standard OpenFOAM class declaration banners.

local class_banner = [=[
namespace Foam
{

/*---------------------------------------------------------------------------*\
                           Class fvMatrix Declaration
\*---------------------------------------------------------------------------*/

class fvMatrix
{
    scalar value_;
};

}
]=]

assert(not formatter.has_line_continuations(class_banner), "Standard class declaration banner incorrectly rejected")

-- Test multiple class declaration banners,
-- as found in Field.H.

local multiple_class_banners = [=[
/*---------------------------------------------------------------------------*\
                          Class FieldBase Declaration
\*---------------------------------------------------------------------------*/

class FieldBase
{};

/*---------------------------------------------------------------------------*\
                           Class Field Declaration
\*---------------------------------------------------------------------------*/

class Field
{};
]=]

assert(
    not formatter.has_line_continuations(multiple_class_banners),
    "Multiple class declaration banners incorrectly rejected"
)

-- Test copyright and class declaration banners
-- appearing together in the same source.

assert(
    not formatter.has_line_continuations(copyright_banner .. "\n" .. class_banner),
    "Combined copyright and class banners incorrectly rejected"
)

-- Test a class banner with Windows line endings.

local windows_banner = class_banner:gsub("\n", "\r\n")

assert(not formatter.has_line_continuations(windows_banner), "CRLF class declaration banner incorrectly rejected")

-- Test a banner with a missing closing delimiter.

local incomplete_banner = [=[
/*---------------------------------------------------------------------------*\
                           Class Example Declaration

class Example
{};
]=]

assert(formatter.has_line_continuations(incomplete_banner), "Incomplete class declaration banner incorrectly accepted")

-- Test a banner containing another continuation.

local unsafe_banner = [=[
/*---------------------------------------------------------------------------*\
                           Class Example Declaration \
\*---------------------------------------------------------------------------*/
]=]

assert(formatter.has_line_continuations(unsafe_banner), "Additional continuation inside banner incorrectly accepted")

-- A valid banner must not conceal a genuine
-- multiline macro elsewhere in the source.

assert(
    formatter.has_line_continuations(class_banner .. "\n" .. multiline_macro),
    "Class declaration banner concealed a multiline macro"
)

print("OpenFOAM documentation banner tests passed")

-- Verify that the shared screening policy
-- accepts recognized documentation banners.

assert(formatter.get_skip_reason(class_banner) == nil, "Class declaration banner rejected by screening")

assert(formatter.get_skip_reason(multiple_class_banners) == nil, "Multiple class banners rejected by screening")

-- Verify that formatting actually takes place
-- when a recognized banner is present.

local banner_pipeline_input = class_banner .. "\nscalar value=a+b;\n"

local banner_pipeline_output, banner_pipeline_error = formatter.format(banner_pipeline_input, "banner-test.H")

assert(banner_pipeline_error == nil, "Banner formatting failed:\n" .. tostring(banner_pipeline_error))

assert(
    banner_pipeline_output:find("scalar value = a + b;", 1, true),
    "Source containing a class banner was not formatted"
)

-- Verify lexical preservation.

local banner_valid, banner_reason = formatter.verify_tokens(banner_pipeline_input, banner_pipeline_output)

assert(banner_valid, "Banner formatting changed tokens:\n" .. tostring(banner_reason))

-- Verify pipeline idempotence.

local banner_second, banner_second_error = formatter.format(banner_pipeline_output, "banner-test.H")

assert(banner_second_error == nil and banner_second == banner_pipeline_output, "Banner formatting is not idempotent")

print("OpenFOAM documentation banner pipeline tests passed")

-- Test additional OpenFOAM documentation
-- banner variants identified during library
-- regression testing.

local namespace_banner_titles = {
    "Namespace fvc functions Declaration",
    "Namespace fvm functions Declaration",
    "Namespace fvm Functions",
    "Namespace fvc Functions",
    "Namespace Foam::fvc Declaration",
    "Namespace Foam::fvm Declaration",
}

local function make_documentation_banner(title)
    return "/*---------------------------------------------------------------------------*\\\n"
        .. "                     "
        .. title
        .. "\n"
        .. "\\*---------------------------------------------------------------------------*/\n"
end

for _, title in ipairs(namespace_banner_titles) do
    local banner = make_documentation_banner(title)

    assert(not formatter.has_line_continuations(banner), "Namespace banner incorrectly rejected:\n" .. title)

    assert(formatter.get_skip_reason(banner) == nil, "Namespace banner rejected by screening:\n" .. title)
end

print("Namespace documentation banner tests passed")

-- Test a copyright banner containing whitespace
-- immediately before the backslash, as observed
-- in EulerDdtScheme.C.

local spaced_copyright_banner = [=[
/*---------------------------------------------------------------------------* \
  =========                 |
  \\      /  F ield         | OpenFOAM
   \\    /   O peration     |
    \\  /    A nd           |
     \\/     M anipulation  |
\*---------------------------------------------------------------------------*/

scalar a=b*c;
]=]

assert(
    not formatter.has_line_continuations(spaced_copyright_banner),
    "Copyright banner with whitespace incorrectly rejected"
)

assert(
    formatter.get_skip_reason(spaced_copyright_banner) == nil,
    "Copyright banner with whitespace rejected by screening"
)

print("Copyright banner variant tests passed")

-- Verify that unrecognized documentation titles
-- remain unsupported.

local unsupported_titles = {
    "Another comment",
    "Ordinary multiline comment",
    "Namespace",
    "Class",
    "Class Example Something",
}

for _, title in ipairs(unsupported_titles) do
    assert(
        formatter.has_line_continuations(make_documentation_banner(title)),
        "Unrecognized banner incorrectly accepted:\n" .. title
    )
end

-- A recognized namespace banner must not
-- conceal a genuine multiline macro.

assert(
    formatter.has_line_continuations(
        make_documentation_banner("Namespace fvc functions Declaration") .. "\n" .. multiline_macro
    ),
    "Namespace banner concealed a multiline macro"
)

print("Extended documentation banner safety tests passed")

-- Test formatting and idempotence with
-- the newly supported banner variants.

local banner_variants = {
    spaced_copyright_banner,
}

for _, title in ipairs(namespace_banner_titles) do
    banner_variants[#banner_variants + 1] = make_documentation_banner(title) .. "\nscalar a=b+c;\n"
end

for i, source in ipairs(banner_variants) do
    local filename = "banner-variant-" .. i .. ".H"

    local output, reason = formatter.format(source, filename)

    assert(reason == nil, "Banner variant rejected:\n" .. tostring(reason))

    assert(output ~= source, "Source containing banner variant was not formatted")

    local valid, verification_error = formatter.verify_tokens(source, output)

    assert(valid, tostring(verification_error))

    local second, second_error = formatter.format(output, filename)

    assert(second_error == nil and second == output, "Banner variant formatting is not idempotent")
end

print("Extended documentation banner pipeline tests passed")

-- ============================================================
-- Mandatory final line-continuation verification
-- ============================================================

local continuation_input = [=[
#define VALUE \
    10
]=]

-- Construct a source with the same physical tokens
-- but without a backslash-newline continuation.

local safe_continuation_input = [=[
void test()
{
    scalar value = a + b;
}
]=]

-- Inject an unsupported continuation into the output.

local unsafe_continuation_output = [=[
void test()
{
    scalar value = a + \
        b;
}
]=]

-- Confirm that the input passes initial screening.

assert(not formatter.has_line_continuations(safe_continuation_input))

assert(formatter.has_line_continuations(unsafe_continuation_output))

-- Temporarily bypass the earlier verification stages
-- to isolate and exercise the final continuation guard.

local macros = require("configs.openfoam-macros")
local positions = require("configs.openfoam-positions")

local saved_restore = macros.restore_arguments
local saved_tokens = formatter.verify_tokens
local saved_preprocessor = formatter.verify_preprocessor_directives
local saved_macros = macros.verify
local saved_positions = positions.verify

macros.restore_arguments = function()
    return unsafe_continuation_output
end

formatter.verify_tokens = function()
    return true
end

formatter.verify_preprocessor_directives = function()
    return true
end

macros.verify = function()
    return true
end

positions.verify = function()
    return true
end

local ok, output, reason = pcall(formatter.format, safe_continuation_input, "final-continuation-safety-test.C")

-- Restore all original functions.

macros.restore_arguments = saved_restore
formatter.verify_tokens = saved_tokens
formatter.verify_preprocessor_directives = saved_preprocessor
macros.verify = saved_macros
positions.verify = saved_positions

assert(ok, "Final continuation test raised an error:\n" .. tostring(output))

assert(output == safe_continuation_input, "Unsupported output continuation was not rejected")

assert(
    reason and reason:find("Formatted source contains an unsupported line continuation", 1, true),
    "Unexpected rejection reason:\n" .. tostring(reason)
)

print("Mandatory final continuation verification tests passed")
