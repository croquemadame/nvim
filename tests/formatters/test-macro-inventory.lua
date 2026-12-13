-- OpenFOAM formatter tests: macro-inventory
local macros = require("configs.openfoam-macros")

-- Test OpenFOAM macro inventory handling.


local inventory = macros.load_inventory()

local inventory_count = 0

for _ in pairs(inventory) do
    inventory_count = inventory_count + 1
end

assert(inventory_count >= 600, "Incomplete OpenFOAM macro inventory: " .. inventory_count)

local required_macros = {
    "TypeName",
    "ClassName",
    "forAll",
    "forAllIter",
    "FOAM_DEPRECATED_FOR",
    "defineTypeNameAndDebug",
    "addToRunTimeSelectionTable",
    "addNamedToRunTimeSelectionTable",
    "declareRunTimeSelectionTable",
    "defineRunTimeSelectionTable",
}

for _, name in ipairs(required_macros) do
    assert(inventory[name], "Missing OpenFOAM macro: " .. name)
end

print("Macro inventory loading tests passed")

-- Verify that the inventory is cached.

assert(macros.load_inventory() == inventory, "Macro inventory is not being cached")

macros.clear_cache()

local reloaded_inventory = macros.load_inventory()

assert(reloaded_inventory ~= inventory, "Macro inventory cache was not cleared")

assert(reloaded_inventory.TypeName, "Reloaded inventory is incomplete")

print("Macro inventory caching tests passed")

-- Test discovery of locally defined macros.

local local_macro_source = [=[
#define LOCAL_MULTIPLY(x) (2*x)
#define LOCAL_STRINGIFY(x) #x

#define LOCAL_VALUE 10

#define LOCAL_OBJECT_LIKE (x)

#define LOCAL_MULTILINE\
(x, y) ((x)*(y))

#define LOCAL_EMPTY() 0
]=]

local local_names = macros.discover_local_macros(local_macro_source)

assert(local_names.LOCAL_MULTIPLY)
assert(local_names.LOCAL_STRINGIFY)
assert(local_names.LOCAL_MULTILINE)
assert(local_names.LOCAL_EMPTY)

-- Object-like macros must not be classified
-- as function-like macro definitions.

assert(not local_names.LOCAL_VALUE)
assert(not local_names.LOCAL_OBJECT_LIKE)

-- Test Windows line endings.

local windows_macro_source = "#define WINDOWS_MACRO\\\r\n(x) (x)\r\n"

assert(macros.discover_local_macros(windows_macro_source).WINDOWS_MACRO)

print("Local macro discovery tests passed")

-- Test combining bundled and local macros.

local combined_names = macros.get_macro_names(local_macro_source)

assert(combined_names.TypeName)
assert(combined_names.forAll)
assert(combined_names.LOCAL_MULTIPLY)
assert(combined_names.LOCAL_MULTILINE)

-- Local definitions must not contaminate
-- the cached global inventory.

assert(not macros.load_inventory().LOCAL_MULTIPLY, "Local macro contaminated global inventory")

assert(not macros.get_macro_names("").LOCAL_MULTIPLY, "Local macro leaked into another source file")

print("Combined macro inventory tests passed")

-- Test explicitly configured macro names.

local saved_additional = macros.additional_macros

macros.additional_macros = {
    "MY_CUSTOM_MACRO",
    "MY_CUSTOM_STRINGIFY",
}

local custom_names = macros.get_macro_names(local_macro_source)

macros.additional_macros = saved_additional

assert(custom_names.MY_CUSTOM_MACRO)
assert(custom_names.MY_CUSTOM_STRINGIFY)
assert(custom_names.LOCAL_MULTIPLY)
assert(custom_names.TypeName)

assert(not macros.load_inventory().MY_CUSTOM_MACRO, "Custom macro contaminated cached inventory")

print("Custom macro configuration tests passed")
