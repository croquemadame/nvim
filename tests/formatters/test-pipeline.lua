-- OpenFOAM formatter tests: pipeline
local formatter = require("configs.openfoam-format")

-- Test the complete formatting pipeline.

local pipeline_input = [[
int main(int argc,char *argv[])
{
#include "createFields.H"

scalar Re = rho * mag(U) * L / mu;

Info << "Re = " << Re << endl;

fvVectorMatrix UEqn
(
    fvm::ddt(U)
        + fvm::div(phi, U)
        - fvm::laplacian(nu, U)
);

return 0;
}
]]

local pipeline_expected = [[
int main(int argc, char* argv[])
{
    #include "createFields.H"

    scalar Re = rho*mag(U)*L/mu;

    Info<< "Re = " << Re << endl;

    fvVectorMatrix UEqn
    (
        fvm::ddt(U)
      + fvm::div(phi, U)
      - fvm::laplacian(nu, U)
    );

    return 0;
}
]]

local pipeline_output = formatter.format(pipeline_input, "test.C")

assert(pipeline_output == pipeline_expected, "Complete pipeline formatting failed:\n" .. pipeline_output)

-- Test idempotence of the entire pipeline.
assert(formatter.format(pipeline_output, "test.C") == pipeline_output, "Complete formatting pipeline is not idempotent")

-- Test protected formatting.
local protected_source = [[
// clang-format off
scalar   a=b * c;
// clang-format on
]]

assert(formatter.format(protected_source, "test.C") == protected_source, "Protected formatting was modified")

print("Complete formatting pipeline tests passed")
