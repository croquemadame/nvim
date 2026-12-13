-- OpenFOAM formatter tests: includes-and-indentation
local formatter = require("configs.openfoam-format")

-- Test indentation of embedded includes.

local includes_input = [[
#include "fvCFD.H"
#include "pisoControl.H"

int main(int argc, char *argv[])
{
#include "createTime.H"
#include "createMesh.H"

    while (runTime.loop())
    {
#include "CourantNo.H"

        if (piso.momentumPredictor())
        {
#include "UEqn.H"
        }
    }

    return 0;
}
]]

local includes_expected = [[
#include "fvCFD.H"
#include "pisoControl.H"

int main(int argc, char *argv[])
{
    #include "createTime.H"
    #include "createMesh.H"

    while (runTime.loop())
    {
        #include "CourantNo.H"

        if (piso.momentumPredictor())
        {
            #include "UEqn.H"
        }
    }

    return 0;
}
]]

local includes_output = formatter.format_includes(includes_input)

assert(includes_output == includes_expected, "OpenFOAM include indentation failed")

-- Verify idempotence.
assert(formatter.format_includes(includes_output) == includes_output, "Include formatter is not idempotent")

print("Include formatting tests passed")

-- Test preservation of header fragment indentation.

local fragment_original = [[
    // Momentum predictor

    MRF.correctBoundaryVelocity(U);

    if (simple.momentumPredictor())
    {
        solve(UEqn);
    }
]]

local fragment_formatted = [[
// Momentum predictor

MRF.correctBoundaryVelocity(U);

if (simple.momentumPredictor())
{
    solve(UEqn);
}
]]

local base_indent = formatter.get_base_indent(fragment_original)

assert(base_indent == 4, "Incorrect fragment base indentation")

local fragment_output = formatter.restore_base_indent(fragment_formatted, base_indent)

assert(fragment_output == fragment_original, "Fragment indentation restoration failed")

-- Test idempotence.
assert(
    formatter.restore_base_indent(fragment_output, base_indent) == fragment_output,
    "Fragment indentation is not idempotent"
)

-- Test a regular source file.
assert(formatter.get_base_indent(includes_expected) == 0, "Incorrect regular source indentation")

-- Test an empty source.
assert(formatter.get_base_indent("") == 0, "Incorrect empty source indentation")

-- Test an eight-space indentation level.
assert(formatter.get_base_indent("        solve(UEqn);\n") == 8, "Incorrect nested fragment indentation")

-- Test reduction of indentation.
assert(formatter.restore_base_indent(fragment_original, 0) == fragment_formatted, "Indentation reduction failed")

print("Fragment indentation tests passed")
