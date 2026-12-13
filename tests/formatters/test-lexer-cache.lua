local lexer = require("configs.openfoam-lexer")
local formatter = require("configs.openfoam-format")

-- ============================================================
-- Cache reuse and exact source keys
-- ============================================================

local source_a = "scalar a=b*c;\n"
local source_b = "scalar a = b * c;\n"

local saved_tokenize = lexer.tokenize
local tokenize_calls = 0

lexer.tokenize = function(...)
    tokenize_calls = tokenize_calls + 1

    return saved_tokenize(...)
end

local previous = lexer.begin_cache()

local ok, err = pcall(function()
    assert(lexer.cache_is_active())

    local a1 = assert(lexer.get_positioned_tokens(source_a))

    local a2 = assert(lexer.get_positioned_tokens(source_a))

    assert(tokenize_calls == 1, "Identical source was tokenized twice")

    assert(rawequal(a1, a2), "Cached token array was not reused")

    local b1 = assert(lexer.get_positioned_tokens(source_b))

    assert(tokenize_calls == 2, "Modified source did not trigger tokenization")

    assert(not rawequal(a1, b1), "Different source reused incorrect tokens")

    assert(lexer.compare_tokens(a1, b1), "Lexical comparison failed")

    local b2 = assert(lexer.get_positioned_tokens(source_b))

    assert(rawequal(b1, b2), "Formatted source cache was not reused")

    assert(tokenize_calls == 2)
end)

lexer.end_cache(previous)
lexer.tokenize = saved_tokenize

assert(ok, tostring(err))
assert(not lexer.cache_is_active())

print("Lexical cache reuse tests passed")

-- ============================================================
-- No caching outside an explicit scope
-- ============================================================

local uncached_a = assert(lexer.get_positioned_tokens(source_a))

local uncached_b = assert(lexer.get_positioned_tokens(source_a))

assert(not rawequal(uncached_a, uncached_b), "Tokens were cached outside a cache scope")

assert(vim.deep_equal(uncached_a, uncached_b), "Uncached lexical results differ")

print("Lexical cache scope tests passed")

-- ============================================================
-- Cache lexical failures
-- ============================================================

local malformed = 'const char* text = "Hello'

tokenize_calls = 0

lexer.tokenize = function(...)
    tokenize_calls = tokenize_calls + 1

    return saved_tokenize(...)
end

previous = lexer.begin_cache()

ok, err = pcall(function()
    local tokens1, error1 = lexer.get_positioned_tokens(malformed)

    local tokens2, error2 = lexer.get_positioned_tokens(malformed)

    assert(tokens1 == nil)
    assert(tokens2 == nil)

    assert(error1 and error1 == error2, "Cached lexical error differs")

    assert(tokenize_calls == 1, "Lexical failure was not cached")
end)

lexer.end_cache(previous)
lexer.tokenize = saved_tokenize

assert(ok, tostring(err))
assert(not lexer.cache_is_active())

print("Lexical cache error tests passed")

-- ============================================================
-- Nested cache scopes
-- ============================================================

local outer_previous = lexer.begin_cache()

local outer_tokens = assert(lexer.get_positioned_tokens(source_a))

local inner_previous = lexer.begin_cache()

local inner_tokens = assert(lexer.get_positioned_tokens(source_a))

assert(not rawequal(outer_tokens, inner_tokens), "Nested cache reused outer token array")

lexer.end_cache(inner_previous)

local restored_tokens = assert(lexer.get_positioned_tokens(source_a))

assert(rawequal(outer_tokens, restored_tokens), "Outer cache was not restored")

lexer.end_cache(outer_previous)

assert(not lexer.cache_is_active())

print("Nested lexical cache tests passed")

-- ============================================================
-- Cache cleanup after successful formatting
-- ============================================================

local pipeline_source = [[
void test()
{
    scalar value=a+b;
}
]]

local output, reason = formatter.format(pipeline_source, "cache-success-test.C")

assert(reason == nil, tostring(reason))
assert(output ~= pipeline_source)

assert(not lexer.cache_is_active(), "Cache retained after successful formatting")

assert(formatter.verify_tokens(pipeline_source, output))

local second, second_error = formatter.format(output, "cache-success-test.C")

assert(second_error == nil)
assert(second == output)
assert(not lexer.cache_is_active())

print("Successful formatting cache cleanup tests passed")

-- ============================================================
-- Cache cleanup after unsupported-source screening
-- ============================================================

local skipped_source = [=[
#define MULTIPLY(x) \
    (2*x)
]=]

local skipped_output, skipped_error = formatter.format(skipped_source, "cache-skip-test.C")

assert(skipped_output == skipped_source)
assert(skipped_error == nil)

assert(not lexer.cache_is_active(), "Cache retained after screening")

print("Skipped formatting cache cleanup tests passed")

-- ============================================================
-- Cache cleanup after safety rejection
-- ============================================================

local saved_verify = formatter.verify_preprocessor_directives

formatter.verify_preprocessor_directives = function()
    return false, "Injected cache safety rejection"
end

local rejection_ok, rejected_output, rejection_reason =
    pcall(formatter.format, pipeline_source, "cache-rejection-test.C")

formatter.verify_preprocessor_directives = saved_verify

assert(rejection_ok)
assert(rejected_output == pipeline_source)

assert(rejection_reason == "Injected cache safety rejection")

assert(not lexer.cache_is_active(), "Cache retained after safety rejection")

print("Rejected formatting cache cleanup tests passed")

-- ============================================================
-- Cache cleanup after unexpected execution error
-- ============================================================

local saved_clang_format = formatter.run_clang_format

formatter.run_clang_format = function()
    assert(lexer.cache_is_active(), "Cache not active during formatting")

    error("Injected formatter execution error")
end

local execution_ok, execution_error = pcall(formatter.format, pipeline_source, "cache-error-test.C")

formatter.run_clang_format = saved_clang_format

assert(not execution_ok)

assert(tostring(execution_error):find("Injected formatter execution error", 1, true))

assert(not lexer.cache_is_active(), "Cache retained after execution error")

print("Failed formatting cache cleanup tests passed")
