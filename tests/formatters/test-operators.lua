-- OpenFOAM formatter tests: operators
local formatter = require("configs.openfoam-format")

-- Test arithmetic operator spacing.

local binary_input = [[
scalar Re = rho * mag(U) * L / mu;

volScalarField rAU(1.0 / UEqn.A());

U = HbyA - rAU * fvc::grad(p);

scalar a = b * c + d / e;

char *ptr;
scalar value = *ptr;

a *= b;
a /= b;

scalar x = b / *ptr;

const char *message = "a * b / c";

// a * b / c

/* a * b / c */

scalar y = a*b/c;
]]

local binary_expected = [[
scalar Re = rho*mag(U)*L/mu;

volScalarField rAU(1.0/UEqn.A());

U = HbyA - rAU*fvc::grad(p);

scalar a = b*c + d/e;

char *ptr;
scalar value = *ptr;

a *= b;
a /= b;

scalar x = b / *ptr;

const char *message = "a * b / c";

// a * b / c

/* a * b / c */

scalar y = a*b/c;
]]

local binary_output = formatter.format_binary_operators(binary_input)

assert(binary_output == binary_expected, "Binary operator formatting failed:\n" .. binary_output)

-- Verify idempotence.
assert(formatter.format_binary_operators(binary_output) == binary_output, "Binary operator formatter is not idempotent")

print("Binary operator formatting tests passed")
