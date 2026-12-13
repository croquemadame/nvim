-- OpenFOAM formatter tests: colons
local formatter = require("configs.openfoam-format")

-- Test inheritance and constructor colon formatting.

local colon_input = [[
template<class Type>
class Example :
    public Base<Type>,
    public refCount
{
public:

    Example(const scalar value) :
        value_(value)
    {}

    Example
    (
        const scalar a,
        const scalar b
    ) :
        value_(a + b)
    {}

private:

    scalar value_;
};

Example<double>::Example() :
    value_(0)
{}

struct Bits
{
    unsigned int flag : 1;
};

void test()
{
    scalar a = condition ? b : c;

label:
    return;
}
]]

local colon_expected = [[
template<class Type>
class Example
:
    public Base<Type>,
    public refCount
{
public:

    Example(const scalar value)
    :
        value_(value)
    {}

    Example
    (
        const scalar a,
        const scalar b
    )
    :
        value_(a + b)
    {}

private:

    scalar value_;
};

Example<double>::Example()
:
    value_(0)
{}

struct Bits
{
    unsigned int flag : 1;
};

void test()
{
    scalar a = condition ? b : c;

label:
    return;
}
]]

local colon_output = formatter.format_colons(colon_input)

assert(colon_output == colon_expected, "Colon formatting failed:\n" .. colon_output)

-- Idempotence.
assert(formatter.format_colons(colon_output) == colon_output, "Colon formatting is not idempotent")

-- Lexical token preservation.
local colon_valid, colon_error = formatter.verify_tokens(colon_input, colon_output)

assert(colon_valid, "Colon formatting changed tokens: " .. tostring(colon_error))

print("Colon formatting tests passed")

-- Test colon formatting through the complete pipeline.

local colon_pipeline_output = formatter.format(colon_input, "Example.H")

assert(colon_pipeline_output:find("\nclass Example\n:\n", 1, true), "Pipeline failed to format inheritance colon")

assert(
    colon_pipeline_output:find("\nExample<double>::Example()\n:\n", 1, true),
    "Pipeline failed to format constructor colon"
)

assert(
    formatter.format(colon_pipeline_output, "Example.H") == colon_pipeline_output,
    "Colon formatting pipeline is not idempotent"
)

local colon_pipeline_valid, colon_pipeline_error = formatter.verify_tokens(colon_input, colon_pipeline_output)

assert(colon_pipeline_valid, "Colon formatting pipeline changed tokens: " .. tostring(colon_pipeline_error))

print("Colon formatting pipeline tests passed")


-- Regression tests for standalone colon indentation.

local standalone_input = [[
template<class Type>
class Example
    :
    public Base<Type>
{
public:

    constexpr Example() noexcept
        :
        value_(0)
    {}

    explicit Example(Type value) noexcept
        :
        value_(value)
    {}

    Example
    (
        const Type a,
        const Type b
    )
        :
        value_(a + b)
    {}

    Example(const Example& rhs)
    :
        value_(rhs.value_)
    {}

private:

    Type value_;
};

Example<double>::Example()
    :
    value_(0)
{}
]]

local standalone_expected = [[
template<class Type>
class Example
:
    public Base<Type>
{
public:

    constexpr Example() noexcept
    :
        value_(0)
    {}

    explicit Example(Type value) noexcept
    :
        value_(value)
    {}

    Example
    (
        const Type a,
        const Type b
    )
    :
        value_(a + b)
    {}

    Example(const Example& rhs)
    :
        value_(rhs.value_)
    {}

private:

    Type value_;
};

Example<double>::Example()
:
    value_(0)
{}
]]

local standalone_output = formatter.format_colons(standalone_input)

assert(
    standalone_output == standalone_expected,
    "Standalone colon indentation failed:\n" .. standalone_output
)

assert(
    formatter.format_colons(standalone_output) == standalone_output,
    "Standalone colon formatting is not idempotent"
)

local standalone_valid, standalone_error =
    formatter.verify_tokens(standalone_input, standalone_output)

assert(
    standalone_valid,
    "Standalone colon formatting changed tokens: "
        .. tostring(standalone_error)
)

print("Standalone colon formatting tests passed")

-- Reproduce the original BitOps.H regression.

local bitops_input = [[
template<class UIntType>
struct bitInfo
{
    typedef UIntType value_type;
    value_type value;

    constexpr bitInfo() noexcept : value(0) {}

    explicit bitInfo(UIntType val) noexcept : value(val) {}
};
]]

local bitops_first, bitops_first_error =
    formatter.format(bitops_input, "BitOps.H")

assert(not bitops_first_error, tostring(bitops_first_error))

assert(
    bitops_first:find(
        "    constexpr bitInfo() noexcept\n    :\n",
        1,
        true
    ),
    "Incorrect constructor colon indentation:\n" .. bitops_first
)

assert(
    bitops_first:find(
        "    explicit bitInfo(UIntType val) noexcept\n    :\n",
        1,
        true
    ),
    "Incorrect explicit constructor colon indentation"
)

assert(
    not formatter.get_skip_reason(bitops_first),
    "Formatted constructor source became unsupported"
)

local bitops_second, bitops_second_error =
    formatter.format(bitops_first, "BitOps.H")

assert(not bitops_second_error, tostring(bitops_second_error))

assert(
    bitops_second == bitops_first,
    "Constructor colon pipeline is not idempotent:\n"
        .. bitops_second
)

local bitops_valid, bitops_error =
    formatter.verify_tokens(bitops_input, bitops_first)

assert(
    bitops_valid,
    "Constructor formatting changed tokens: "
        .. tostring(bitops_error)
)

print("Constructor colon regression tests passed")
