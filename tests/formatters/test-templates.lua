-- OpenFOAM formatter tests: templates
local formatter = require("configs.openfoam-format")

-- Test multiline template argument formatting.

local template_input = [[
template<class Type>
class Example
{
    typename Expression::fvMatrixConstRefWrap<
        fvMatrix<Type>
    >
    expr() const;

    void test()
    {
        Field<Type>& psi =
            const_cast<
                GeometricField<Type, fvPatchField, volMesh>&
            >(psi_);

        tmp<volScalarField> t;

        List<List<Type>> values;

        scalar a = b < c;

        label n = x >> 2;
    }
};
]]

local template_expected = [[
template<class Type>
class Example
{
    typename Expression::fvMatrixConstRefWrap
    <
        fvMatrix<Type>
    >
    expr() const;

    void test()
    {
        Field<Type>& psi =
            const_cast
            <
                GeometricField<Type, fvPatchField, volMesh>&
            >(psi_);

        tmp<volScalarField> t;

        List<List<Type>> values;

        scalar a = b < c;

        label n = x >> 2;
    }
};
]]

local template_output = formatter.format_template_brackets(template_input)

assert(template_output == template_expected, "Template bracket formatting failed:\n" .. template_output)

-- Verify idempotence.
assert(
    formatter.format_template_brackets(template_output) == template_output,
    "Template bracket formatting is not idempotent"
)

-- Verify lexical token preservation.
local template_valid, template_error = formatter.verify_tokens(template_input, template_output)

assert(template_valid, "Template formatting changed tokens: " .. tostring(template_error))

-- Preserve single-line template arguments.
local single_line_templates = [[
tmp<volScalarField> t;
List<List<Type>> values;
const_cast<scalar&>(value);
]]

assert(
    formatter.format_template_brackets(single_line_templates) == single_line_templates,
    "Single-line template arguments were modified"
)

-- Preserve comparison and shift operators.
local non_template_angles = [[
scalar a = b < c;
scalar b = a > c;
label n = x >> 2;
label m = x << 2;
]]

assert(
    formatter.format_template_brackets(non_template_angles) == non_template_angles,
    "Non-template angle operators were modified"
)

-- Preserve existing OpenFOAM layout.
assert(
    formatter.format_template_brackets(template_expected) == template_expected,
    "Existing OpenFOAM template layout was modified"
)

print("Template bracket formatting tests passed")

-- Test template bracket formatting through
-- the complete formatting pipeline.

local template_pipeline_output = formatter.format(template_input, "Example.H")

assert(
    template_pipeline_output:find("fvMatrixConstRefWrap\n    <\n", 1, true),
    "Pipeline failed to format multiline template type:\n" .. template_pipeline_output
)

assert(
    template_pipeline_output:find("const_cast\n            <\n", 1, true),
    "Pipeline failed to format multiline type cast:\n" .. template_pipeline_output
)

-- Verify full-pipeline idempotence.
local template_pipeline_second = formatter.format(template_pipeline_output, "Example.H")

assert(
    template_pipeline_second == template_pipeline_output,
    "Template formatting pipeline is not idempotent:\n" .. template_pipeline_second
)

-- Verify lexical token preservation.
local template_pipeline_valid, template_pipeline_error =
    formatter.verify_tokens(template_input, template_pipeline_output)

assert(template_pipeline_valid, "Template formatting pipeline changed tokens: " .. tostring(template_pipeline_error))

print("Template formatting pipeline tests passed")
