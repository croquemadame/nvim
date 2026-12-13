-- OpenFOAM formatter tests: equations
local formatter = require("configs.openfoam-format")

-- Test finite-volume equation alignment.

local equations_input = [[
tmp<fvVectorMatrix> tUEqn
(
    fvm::div(phi, U)
        + MRF.DDt(U)
        + turbulence->divDevReff(U)
    == fvOptions(U)
);

fvVectorMatrix UEqn
(
    fvm::ddt(U)
        + fvm::div(phi, U)
        - fvm::laplacian(nu, U)
);

fvScalarMatrix pEqn
(
    fvm::laplacian(rAU, p) == fvc::div(phiHbyA)
);

solve(UEqn == -fvc::grad(p));

surfaceScalarField phiHbyA
(
    "phiHbyA",
    fvc::flux(HbyA)
        + fvc::interpolate(rAU)*fvc::ddtCorr(U, phi)
);

if (a == b)
{
    solve(UEqn);
}
]]

local equations_expected = [[
tmp<fvVectorMatrix> tUEqn
(
    fvm::div(phi, U)
  + MRF.DDt(U)
  + turbulence->divDevReff(U)
 ==
    fvOptions(U)
);

fvVectorMatrix UEqn
(
    fvm::ddt(U)
  + fvm::div(phi, U)
  - fvm::laplacian(nu, U)
);

fvScalarMatrix pEqn
(
    fvm::laplacian(rAU, p) == fvc::div(phiHbyA)
);

solve(UEqn == -fvc::grad(p));

surfaceScalarField phiHbyA
(
    "phiHbyA",
    fvc::flux(HbyA)
  + fvc::interpolate(rAU)*fvc::ddtCorr(U, phi)
);

if (a == b)
{
    solve(UEqn);
}
]]

local equations_output = formatter.format_equations(equations_input)

assert(equations_output == equations_expected, "Equation formatting failed:\n" .. equations_output)

-- Verify idempotence.
assert(formatter.format_equations(equations_output) == equations_output, "Equation formatter is not idempotent")

print("Finite-volume equation formatting tests passed")

-- Test nested finite-volume operand indentation.

local operand_input = [[
void test()
{
    fvScalarMatrix omegaEqn
    (
        fvm::ddt(alpha, rho, omega_)
      + fvm::div(alphaRhoPhi, omega_)
      - fvm::SuSp
               (
                   alpha()*rho()*CDkOmega(),
                   omega_
               )
      + fvm::Sp(beta*omega_(), omega_)
     ==
        omegaSource()
    );
}
]]

local operand_expected = [[
void test()
{
    fvScalarMatrix omegaEqn
    (
        fvm::ddt(alpha, rho, omega_)
      + fvm::div(alphaRhoPhi, omega_)
      - fvm::SuSp
        (
            alpha()*rho()*CDkOmega(),
            omega_
        )
      + fvm::Sp(beta*omega_(), omega_)
     ==
        omegaSource()
    );
}
]]

local operand_output, operand_error = formatter.format_equation_operands(operand_input)

assert(
    operand_output == operand_expected,
    "Finite-volume operand formatting failed:\n" .. tostring(operand_error) .. "\n" .. operand_output
)

-- Verify idempotence.
assert(formatter.format_equation_operands(operand_output) == operand_output, "Operand formatting is not idempotent")

-- Verify lexical token preservation.
local operand_valid, operand_reason = formatter.verify_tokens(operand_input, operand_output)

assert(operand_valid, "Operand formatting changed tokens: " .. tostring(operand_reason))

-- Preserve ordinary function expressions.
local ordinary_operand = [[
scalar value
(
    a
  + calculate
        (
            b,
            c
        )
);
]]

assert(
    formatter.format_equation_operands(ordinary_operand) == ordinary_operand,
    "Ordinary function operand was modified"
)

-- Preserve single-line finite-volume calls.
local single_line_operand = [[
fvScalarMatrix eqn
(
    fvm::ddt(U)
  + fvm::div(phi, U)
  - fvm::laplacian(nu, U)
);
]]

assert(
    formatter.format_equation_operands(single_line_operand) == single_line_operand,
    "Single-line operand was modified"
)

print("Finite-volume operand formatting tests passed")

-- Test finite-volume operand indentation through
-- the complete formatting pipeline.

local operand_pipeline_output = formatter.format(operand_input, "test.C")

assert(
    operand_pipeline_output == operand_expected,
    "Finite-volume operand pipeline formatting failed:\n" .. operand_pipeline_output
)

-- Verify full-pipeline idempotence.
local operand_pipeline_second = formatter.format(operand_pipeline_output, "test.C")

assert(operand_pipeline_second == operand_pipeline_output, "Finite-volume operand pipeline is not idempotent")

-- Verify lexical token preservation.
local operand_pipeline_valid, operand_pipeline_error = formatter.verify_tokens(operand_input, operand_pipeline_output)

assert(operand_pipeline_valid, "Finite-volume operand pipeline changed tokens: " .. tostring(operand_pipeline_error))

print("Finite-volume operand pipeline tests passed")
