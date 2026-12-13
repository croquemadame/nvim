-- OpenFOAM formatter tests: classes
local formatter = require("configs.openfoam-format")

-- Test restoration of class member layout.

local class_original = [[
class Example
{
    scalar value_;

public:

    // Constructors

        Example();

        Example
        (
            const scalar value
        );

    // Member Functions

        // Evaluation functions

            virtual void evaluate
            (
                const scalar value
            ) const;

        // Access

            scalar value() const
            {
                return value_;
            }
};
]]

local class_formatted = [[
class Example
{
    scalar value_;

public:

    // Constructors

    Example();

    Example
    (
        const scalar value
    );

    // Member Functions

    // Evaluation functions

    virtual void evaluate
    (
        const scalar value
    ) const;

    // Access

    scalar value() const
    {
        return value_;
    }
};
]]

local restored, restore_error = formatter.restore_class_layout(class_original, class_formatted)

assert(restored == class_original, "Class layout restoration failed:\n" .. tostring(restore_error) .. "\n" .. restored)

-- Check idempotence of layout restoration.
local restored_again = formatter.restore_class_layout(class_original, restored)

assert(restored_again == restored, "Class layout restoration is not idempotent")

-- Verify lexical token preservation.
local class_valid, class_error = formatter.verify_tokens(class_original, restored)

assert(class_valid, "Class layout changed source tokens: " .. tostring(class_error))

-- Reject restoration when tokens do not match.
local changed_class = class_formatted:gsub("scalar value_;", "scalar other_;")

local rejected, rejection_reason = formatter.restore_class_layout(class_original, changed_class)

assert(rejected == changed_class)
assert(rejection_reason ~= nil)

print("Class layout restoration tests passed")

-- Test class layout through the complete pipeline.

local pipeline_class = formatter.format(class_original, "Example.H")

local pipeline_class_second = formatter.format(pipeline_class, "Example.H")

assert(pipeline_class == pipeline_class_second, "Class formatting pipeline is not idempotent")

local pipeline_valid, pipeline_reason = formatter.verify_tokens(class_original, pipeline_class)

assert(pipeline_valid, "Class formatting pipeline changed tokens: " .. tostring(pipeline_reason))

-- Verify preservation of logical indentation.

assert(pipeline_class:find("\n        // Evaluation functions\n", 1, true), "Class subgroup indentation was lost")

assert(pipeline_class:find("\n            virtual void evaluate", 1, true), "Class member indentation was lost")

print("Class formatting pipeline tests passed")
