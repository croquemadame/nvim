-- OpenFOAM formatter tests: parentheses
local formatter = require("configs.openfoam-format")

local input = [[
volScalarField p(
    IOobject(
        "p",
        runTime.timeName(),
        mesh,
        IOobject::MUST_READ,
        IOobject::AUTO_WRITE
    ),
    mesh
);

pisoControl piso(mesh);

void myFunction(
    const fvMesh& mesh,
    const dictionary& dict
);
]]

local expected = [[
volScalarField p
(
    IOobject
    (
        "p",
        runTime.timeName(),
        mesh,
        IOobject::MUST_READ,
        IOobject::AUTO_WRITE
    ),
    mesh
);

pisoControl piso(mesh);

void myFunction
(
    const fvMesh& mesh,
    const dictionary& dict
);
]]

local output = formatter.format_parentheses(input)

print(output)

assert(output == expected, "OpenFOAM parentheses formatting failed")

-- Verify idempotence.
assert(formatter.format_parentheses(output) == output, "Formatter is not idempotent")
