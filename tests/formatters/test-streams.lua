-- OpenFOAM formatter tests: streams
local formatter = require("configs.openfoam-format")

-- Test OpenFOAM stream formatting.

local streams_input = [[
Info << "Starting time loop" << endl;

Info << "Time = " << runTime.timeName() << nl << endl;

Pout << "Processor " << Pstream::myProcNo() << endl;

Foam::Info << "Hello" << Foam::endl;

Sout << "Output" << endl;
Serr << "Error" << endl;

WarningInFunction
    << "Unexpected value" << endl;

FatalErrorInFunction
    << "Invalid field" << exit(FatalError);

label mask = 1 << 3;

std::cout << "Hello" << std::endl;

const char *message = "Info << endl";

// Info << "Comment";

/* Info << "Comment"; */

Info<< "Already formatted" << endl;

Info
    << "Multiline output"
    << endl;
]]

local streams_expected = [[
Info<< "Starting time loop" << endl;

Info<< "Time = " << runTime.timeName() << nl << endl;

Pout<< "Processor " << Pstream::myProcNo() << endl;

Foam::Info<< "Hello" << Foam::endl;

Sout<< "Output" << endl;
Serr<< "Error" << endl;

WarningInFunction
    << "Unexpected value" << endl;

FatalErrorInFunction
    << "Invalid field" << exit(FatalError);

label mask = 1 << 3;

std::cout << "Hello" << std::endl;

const char *message = "Info << endl";

// Info << "Comment";

/* Info << "Comment"; */

Info<< "Already formatted" << endl;

Info
    << "Multiline output"
    << endl;
]]

local streams_output = formatter.format_streams(streams_input)

assert(streams_output == streams_expected, "Stream operator formatting failed:\n" .. streams_output)

-- Verify idempotence.
assert(formatter.format_streams(streams_output) == streams_output, "Stream formatter is not idempotent")

print("Stream operator formatting tests passed")

-- Test joining short OpenFOAM stream statements.

local short_streams_input = [[
Info<< "End\n"
     << endl;

Info<< "\nStarting time loop\n"
     << endl;

Info<< "Reading field p\n"
     << endl;

Foam::Info<< "Hello\n"
           << Foam::endl;

Info<< "First line" << nl
    << "Second line" << nl
    << "Third line" << endl;

Info<< "Output"
    << value;

Info<< "Already formatted" << endl;

std::cout << "Hello"
          << std::endl;

Info<< "Output" // Preserve this comment
    << endl;
]]

local short_streams_expected = [[
Info<< "End\n" << endl;

Info<< "\nStarting time loop\n" << endl;

Info<< "Reading field p\n" << endl;

Foam::Info<< "Hello\n" << Foam::endl;

Info<< "First line" << nl
    << "Second line" << nl
    << "Third line" << endl;

Info<< "Output"
    << value;

Info<< "Already formatted" << endl;

std::cout << "Hello"
          << std::endl;

Info<< "Output" // Preserve this comment
    << endl;
]]

local short_streams_output = formatter.join_short_streams(short_streams_input)

assert(short_streams_output == short_streams_expected, "Short stream joining failed:\n" .. short_streams_output)

assert(
    formatter.join_short_streams(short_streams_output) == short_streams_output,
    "Short stream joining is not idempotent"
)

-- Check the complete pipeline with escaped newlines.
local stream_pipeline_input = [[
Info<< "End\n" << endl;
]]

assert(
    formatter.format(stream_pipeline_input, "test.C") == stream_pipeline_input,
    "Pipeline introduced an unwanted stream line break"
)

print("Short stream joining tests passed")

-- Test multiline stream continuation alignment.

local stream_continuation_input = [[
void test()
{
    Info<< "Pressure: " << p
         << "Velocity: " << U
         << endl;

    Pout<< "Mesh: "
         << mesh.name()
         << endl;

    Foam::Info<< "Pressure: "
               << p
               << endl;

    Info<< "Already formatted" << endl;

    Info
        << "First operator on separate line"
        << endl;

    label n = value
        << 2;

    std::cout << "Message"
              << std::endl;
}
]]

local stream_continuation_expected = [[
void test()
{
    Info<< "Pressure: " << p
        << "Velocity: " << U
        << endl;

    Pout<< "Mesh: "
        << mesh.name()
        << endl;

    Foam::Info<< "Pressure: "
              << p
              << endl;

    Info<< "Already formatted" << endl;

    Info
        << "First operator on separate line"
        << endl;

    label n = value
        << 2;

    std::cout << "Message"
              << std::endl;
}
]]

local stream_continuation_output = formatter.format_stream_continuations(stream_continuation_input)

assert(
    stream_continuation_output == stream_continuation_expected,
    "Stream continuation formatting failed:\n" .. stream_continuation_output
)

-- Verify idempotence.
assert(
    formatter.format_stream_continuations(stream_continuation_output) == stream_continuation_output,
    "Stream continuation formatting is not idempotent"
)

-- Verify lexical token preservation.
local stream_continuation_valid, stream_continuation_error =
    formatter.verify_tokens(stream_continuation_input, stream_continuation_output)

assert(
    stream_continuation_valid,
    "Stream continuation formatting changed tokens: " .. tostring(stream_continuation_error)
)

-- Test standalone executable header fragments.
local stream_fragment = [[
Info<< "Starting simulation"
     << endl;
]]

local stream_fragment_expected = [[
Info<< "Starting simulation"
    << endl;
]]

assert(
    formatter.format_stream_continuations(stream_fragment) == stream_fragment_expected,
    "Standalone stream continuation formatting failed"
)

print("Stream continuation formatting tests passed")

-- Test stream continuation alignment through
-- the complete formatting pipeline.

local stream_pipeline_input = [[
void test()
{
    Info << "Pressure: " << p
         << "Velocity: " << U
         << "Temperature: " << T << endl;

    Foam::Info << "Pressure: " << p
               << "Velocity: " << U
               << "Temperature: " << T << endl;
}
]]

local stream_pipeline_expected = [[
void test()
{
    Info<< "Pressure: " << p
        << "Velocity: " << U
        << "Temperature: " << T << endl;

    Foam::Info<< "Pressure: " << p
              << "Velocity: " << U
              << "Temperature: " << T << endl;
}
]]

local stream_pipeline_output = formatter.format(stream_pipeline_input, "test.C")

assert(
    stream_pipeline_output == stream_pipeline_expected,
    "Stream continuation pipeline formatting failed:\n" .. stream_pipeline_output
)

-- Verify full-pipeline idempotence.
local stream_pipeline_second = formatter.format(stream_pipeline_output, "test.C")

assert(stream_pipeline_second == stream_pipeline_output, "Stream continuation pipeline is not idempotent")

-- Verify lexical token preservation.
local stream_pipeline_valid, stream_pipeline_error =
    formatter.verify_tokens(stream_pipeline_input, stream_pipeline_output)

assert(stream_pipeline_valid, "Stream continuation pipeline changed tokens: " .. tostring(stream_pipeline_error))

print("Stream continuation pipeline tests passed")
