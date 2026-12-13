local M = {}

-- Temporary syntax-tree cache.
-- Active only within an explicit cache scope.
local active_cache = nil

-- Begin a temporary syntax-tree cache scope.
function M.begin_cache()
    local previous = active_cache

    active_cache = {}

    return previous
end

-- End the current cache scope.
function M.end_cache(previous)
    active_cache = previous
end

-- Determine whether caching is currently active.
function M.cache_is_active()
    return active_cache ~= nil
end

-- Obtain a C++ syntax tree for the exact source string.
--
-- Cached parsers, trees and nodes must be treated
-- as read-only objects.
function M.get_root(source)
    if active_cache then
        local cached = active_cache[source]

        if cached then
            return cached.root
        end
    end

    local parser = vim.treesitter.get_string_parser(source, "cpp")

    local trees = parser:parse()

    local tree = trees[1]

    assert(tree, "Tree-sitter did not return a C++ syntax tree")

    local root = tree:root()

    if active_cache then
        active_cache[source] = {
            parser = parser,
            tree = tree,
            root = root,
        }
    end

    return root
end

return M
