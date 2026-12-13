-- OpenFOAM formatter tests: control
local formatter = require("configs.openfoam-format")

-- Test multiline control and return parentheses.

local control_input = [[
scalar test()
{
    if (
        dimensionSet::checking()
            && mat1.dimensions() != mat2.dimensions())
    {
        correct();
    }
    else if (
        mesh.changing()
            || mesh.topoChanging())
    {
        update();
    }

    while (
        runTime.loop()
            && converged == false)
    {
        solve();
    }

    if (debug)
    {
        Info<< "Debug" << endl;
    }

    for (label i = 0; i < nCells; ++i)
    {
        correct();
    }

    return (
        alpha*rho
        + beta
    );
}
]]

local control_expected = [[
scalar test()
{
    if
    (
        dimensionSet::checking()
            && mat1.dimensions() != mat2.dimensions()
    )
    {
        correct();
    }
    else if
    (
        mesh.changing()
            || mesh.topoChanging()
    )
    {
        update();
    }

    while
    (
        runTime.loop()
            && converged == false
    )
    {
        solve();
    }

    if (debug)
    {
        Info<< "Debug" << endl;
    }

    for (label i = 0; i < nCells; ++i)
    {
        correct();
    }

    return
    (
        alpha*rho
        + beta
    );
}
]]

local control_output = formatter.format_control_parentheses(control_input)

assert(control_output == control_expected, "Control parentheses formatting failed:\n" .. control_output)

-- Verify idempotence.
assert(
    formatter.format_control_parentheses(control_output) == control_output,
    "Control parentheses formatting is not idempotent"
)

-- Verify lexical token preservation.
local control_valid, control_error = formatter.verify_tokens(control_input, control_output)

assert(control_valid, "Control formatting changed tokens: " .. tostring(control_error))

-- Preserve single-line conditions and returns.
local single_line_control = [[
scalar test()
{
    if (debug)
    {
        correct();
    }

    while (runTime.loop())
    {
        solve();
    }

    return (alpha*rho);
}
]]

assert(
    formatter.format_control_parentheses(single_line_control) == single_line_control,
    "Single-line control statements were modified"
)

-- Preserve ordinary parenthesized expressions.
local ordinary_parentheses = [[
scalar value =
    (
        alpha
        + beta
    )*rho;
]]

assert(
    formatter.format_control_parentheses(ordinary_parentheses) == ordinary_parentheses,
    "Ordinary parenthesized expression was modified"
)

-- Preserve already formatted OpenFOAM code.
assert(
    formatter.format_control_parentheses(control_expected) == control_expected,
    "Existing OpenFOAM control layout was modified"
)

print("Control parentheses formatting tests passed")

-- Test control parentheses through the
-- complete formatting pipeline.

local control_pipeline_output = formatter.format(control_input, "test.C")

local control_keywords = {
    "if",
    "else if",
    "while",
    "return",
}

for _, keyword in ipairs(control_keywords) do
    assert(
        control_pipeline_output:find("\n    " .. keyword .. "\n    (\n", 1, true),
        "Pipeline failed to format multiline " .. keyword .. ":\n" .. control_pipeline_output
    )
end

-- Preserve single-line conditions.
assert(control_pipeline_output:find("\n    if (debug)\n", 1, true), "Pipeline modified single-line condition")

-- Verify full-pipeline idempotence.
local control_pipeline_second = formatter.format(control_pipeline_output, "test.C")

assert(
    control_pipeline_second == control_pipeline_output,
    "Control formatting pipeline is not idempotent:\n" .. control_pipeline_second
)

-- Verify lexical token preservation.
local control_pipeline_valid, control_pipeline_error = formatter.verify_tokens(control_input, control_pipeline_output)

assert(control_pipeline_valid, "Control formatting pipeline changed tokens: " .. tostring(control_pipeline_error))

print("Control formatting pipeline tests passed")

-- Test logical operator alignment.

local logical_input = [[
void test()
{
    if
    (
        dimensionSet::checking()
            && mat1.dimensions() != mat2.dimensions()
            && debug
    )
    {
        correct();
    }
    else if
    (
        mesh.changing()
            || mesh.topoChanging()
    )
    {
        update();
    }

    while
    (
        runTime.loop()
            && !converged
    )
    {
        solve();
    }

    if (debug && active)
    {
        correct();
    }

    bool active = a && b;
    label value = a & b;
}
]]

local logical_expected = [[
void test()
{
    if
    (
        dimensionSet::checking()
     && mat1.dimensions() != mat2.dimensions()
     && debug
    )
    {
        correct();
    }
    else if
    (
        mesh.changing()
     || mesh.topoChanging()
    )
    {
        update();
    }

    while
    (
        runTime.loop()
     && !converged
    )
    {
        solve();
    }

    if (debug && active)
    {
        correct();
    }

    bool active = a && b;
    label value = a & b;
}
]]

local logical_output = formatter.format_logical_operators(logical_input)

assert(logical_output == logical_expected, "Logical operator formatting failed:\n" .. logical_output)

-- Verify idempotence.
assert(
    formatter.format_logical_operators(logical_output) == logical_output,
    "Logical operator formatting is not idempotent"
)

-- Verify lexical token preservation.
local logical_valid, logical_error = formatter.verify_tokens(logical_input, logical_output)

assert(logical_valid, "Logical formatting changed tokens: " .. tostring(logical_error))

print("Logical operator formatting tests passed")

-- Test logical operator alignment through
-- the complete formatting pipeline.

local logical_pipeline_output = formatter.format(logical_input, "test.C")

local expected_logical_lines = {
    "     && mat1.dimensions() != mat2.dimensions()",
    "     && debug",
    "     || mesh.topoChanging()",
    "     && !converged",
}

for _, line in ipairs(expected_logical_lines) do
    assert(
        logical_pipeline_output:find("\n" .. line .. "\n", 1, true),
        "Pipeline failed to align logical operator:\n" .. line .. "\n\n" .. logical_pipeline_output
    )
end

-- Preserve single-line logical expressions.
assert(logical_pipeline_output:find("if (debug && active)", 1, true), "Pipeline modified single-line logical condition")

-- Verify full-pipeline idempotence.
local logical_pipeline_second = formatter.format(logical_pipeline_output, "test.C")

assert(
    logical_pipeline_second == logical_pipeline_output,
    "Logical formatting pipeline is not idempotent:\n" .. logical_pipeline_second
)

-- Verify lexical token preservation.
local logical_pipeline_valid, logical_pipeline_error = formatter.verify_tokens(logical_input, logical_pipeline_output)

assert(logical_pipeline_valid, "Logical formatting pipeline changed tokens: " .. tostring(logical_pipeline_error))

print("Logical formatting pipeline tests passed")
