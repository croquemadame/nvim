local treesitter = require("configs.openfoam-treesitter")
local lexer = require("configs.openfoam-lexer")
local formatter = require("configs.openfoam-format")

local source_a = "scalar a=b*c;\n"
local source_b = "scalar a = b * c;\n"

-- Cache reuse and exact source keys.

local saved_parser = vim.treesitter.get_string_parser
local parser_calls = 0

vim.treesitter.get_string_parser = function(...)
    parser_calls = parser_calls + 1
    return saved_parser(...)
end

local previous = treesitter.begin_cache()

local ok, err = pcall(function()
    assert(treesitter.cache_is_active())

    local a1 = treesitter.get_root(source_a)
    local a2 = treesitter.get_root(source_a)

    assert(parser_calls == 1)
    assert(rawequal(a1, a2))

    local b1 = treesitter.get_root(source_b)
    local b2 = treesitter.get_root(source_b)

    assert(parser_calls == 2)
    assert(rawequal(b1, b2))
    assert(not rawequal(a1, b1))

    assert(vim.treesitter.get_node_text(a1, source_a) == source_a)
    assert(vim.treesitter.get_node_text(b1, source_b) == source_b)
end)

treesitter.end_cache(previous)
vim.treesitter.get_string_parser = saved_parser

assert(ok, tostring(err))
assert(not treesitter.cache_is_active())

print("Syntax-tree cache reuse and correspondence tests passed")

-- No caching outside an explicit scope.

local uncached_a = treesitter.get_root(source_a)
local uncached_b = treesitter.get_root(source_a)

assert(not rawequal(uncached_a, uncached_b))
assert(uncached_a:sexpr() == uncached_b:sexpr())

print("Syntax-tree cache scope tests passed")

-- Nested cache scopes.

local outer_previous = treesitter.begin_cache()
local outer_root = treesitter.get_root(source_a)

local inner_previous = treesitter.begin_cache()
local inner_root = treesitter.get_root(source_a)

assert(not rawequal(outer_root, inner_root))

treesitter.end_cache(inner_previous)

assert(rawequal(outer_root, treesitter.get_root(source_a)))

treesitter.end_cache(outer_previous)

assert(not treesitter.cache_is_active())

print("Nested syntax-tree cache tests passed")

-- Syntax error recovery.

previous = treesitter.begin_cache()

ok, err = pcall(function()
    local incomplete = "void test( {\n"
    local root = treesitter.get_root(incomplete)

    assert(root:has_error())
    assert(rawequal(root, treesitter.get_root(incomplete)))
    assert(not treesitter.get_root(source_a):has_error())
end)

treesitter.end_cache(previous)

assert(ok, tostring(err))

print("Syntax-tree error recovery cache tests passed")

-- Cache cleanup after successful formatting.

local pipeline_source = [[
void test()
{
    scalar value=a+b;
}
]]

local output, reason =
    formatter.format(pipeline_source, "tree-cache-success.C")

assert(reason == nil, tostring(reason))
assert(output ~= pipeline_source)
assert(not treesitter.cache_is_active())
assert(not lexer.cache_is_active())
assert(formatter.verify_tokens(pipeline_source, output))

local second, second_error =
    formatter.format(output, "tree-cache-success.C")

assert(second_error == nil)
assert(second == output)
assert(not treesitter.cache_is_active())
assert(not lexer.cache_is_active())

print("Successful formatting tree cache cleanup tests passed")

-- Cache cleanup after screening.

local skipped_source = [=[
#define MULTIPLY(x) \
    (2*x)
]=]

local skipped_output, skipped_error =
    formatter.format(skipped_source, "tree-cache-skip.C")

assert(skipped_output == skipped_source)
assert(skipped_error == nil)
assert(not treesitter.cache_is_active())
assert(not lexer.cache_is_active())

print("Skipped formatting tree cache cleanup tests passed")

-- Cache cleanup after safety rejection.

local saved_verify = formatter.verify_preprocessor_directives

formatter.verify_preprocessor_directives = function()
    return false, "Injected tree cache safety rejection"
end

local rejection_ok, rejected_output, rejection_reason =
    pcall(formatter.format, pipeline_source, "tree-cache-rejection.C")

formatter.verify_preprocessor_directives = saved_verify

assert(rejection_ok)
assert(rejected_output == pipeline_source)
assert(rejection_reason == "Injected tree cache safety rejection")
assert(not treesitter.cache_is_active())
assert(not lexer.cache_is_active())

print("Rejected formatting tree cache cleanup tests passed")

-- Cache cleanup after unexpected execution errors.

local saved_parentheses = formatter.format_parentheses

formatter.format_parentheses = function(source)
    assert(treesitter.cache_is_active())
    assert(lexer.cache_is_active())

    treesitter.get_root(source)

    error("Injected Tree-sitter execution error")
end

local execution_ok, execution_error =
    pcall(formatter.format, pipeline_source, "tree-cache-error.C")

formatter.format_parentheses = saved_parentheses

assert(not execution_ok)

assert(
    tostring(execution_error):find(
        "Injected Tree-sitter execution error", 1, true
    )
)

assert(not treesitter.cache_is_active())
assert(not lexer.cache_is_active())

print("Failed formatting tree cache cleanup tests passed")
