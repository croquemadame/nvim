local M = {}

-- Temporary positioned-token cache.
-- Active only within an explicit cache scope.
local active_cache = nil

-- Multi-character C++ punctuators, ordered
-- approximately from longest to shortest.
local operators = {
    "%:%:",
    "<<=",
    ">>=",
    "<=>",
    "->*",
    "...",
    "++",
    "--",
    "->",
    ".*",
    "<<",
    ">>",
    "<=",
    ">=",
    "==",
    "!=",
    "&&",
    "||",
    "+=",
    "-=",
    "*=",
    "/=",
    "%=",
    "&=",
    "|=",
    "^=",
    "::",
    "##",
    "<:",
    ":>",
    "<%",
    "%>",
    "%:",
}

function M.tokenize(source)
    local tokens = {}
    local i = 1
    local n = #source

    local function emit(kind, first, last)
        tokens[#tokens + 1] = {
            kind = kind,
            text = source:sub(first, last),
            start_byte = first - 1,
            end_byte = last,
        }
    end

    while i <= n do
        local c = source:sub(i, i)
        local pair = source:sub(i, i + 1)

        if c:match("%s") then
            i = i + 1

        -- Line comments
        elseif pair == "//" then
            local finish = source:find("\n", i + 2, true)

            finish = finish and finish - 1 or n

            emit("comment", i, finish)
            i = finish + 1

        -- Block comments
        elseif pair == "/*" then
            local finish = source:find("*/", i + 2, true)

            if not finish then
                return nil, string.format("Unterminated block comment at byte %d", i)
            end

            emit("comment", i, finish + 1)
            i = finish + 2

        -- Raw string literals are intentionally unsupported.
        -- Recognize all five standard C++ raw string prefixes.
        elseif
            pair == 'R"'
            or source:sub(i, i + 2) == 'uR"'
            or source:sub(i, i + 2) == 'UR"'
            or source:sub(i, i + 2) == 'LR"'
            or source:sub(i, i + 3) == 'u8R"'
        then
            return nil, "Unsupported raw string literal"

        -- String and character literals
        elseif c == '"' or c == "'" then
            local quote = c
            local first = i
            local closed = false

            i = i + 1

            while i <= n do
                local ch = source:sub(i, i)

                if ch == "\\" then
                    i = i + 2
                elseif ch == quote then
                    emit("literal", first, i)
                    i = i + 1
                    closed = true
                    break
                elseif ch == "\n" or ch == "\r" then
                    return nil, string.format("Unterminated literal at byte %d", first)
                else
                    i = i + 1
                end
            end

            if not closed then
                return nil, string.format("Unterminated literal at byte %d", first)
            end

        -- Preprocessing numbers
        elseif c:match("%d") or (c == "." and source:sub(i + 1, i + 1):match("%d")) then
            local first = i

            i = i + 1

            while i <= n do
                local ch = source:sub(i, i)
                local previous = source:sub(i - 1, i - 1)

                if ch:match("[%w_%.']") then
                    i = i + 1
                elseif (ch == "+" or ch == "-") and previous:match("[eEpP]") then
                    i = i + 1
                else
                    break
                end
            end

            emit("number", first, i - 1)

        -- Identifiers and keywords
        elseif c:match("[%a_]") then
            local first = i

            i = i + 1

            while i <= n and source:sub(i, i):match("[%w_]") do
                i = i + 1
            end

            emit("identifier", first, i - 1)

        -- Operators and punctuation
        else
            local matched = false

            for _, op in ipairs(operators) do
                if source:sub(i, i + #op - 1) == op then
                    emit("operator", i, i + #op - 1)

                    i = i + #op
                    matched = true
                    break
                end
            end

            if not matched then
                emit("punctuation", i, i)
                i = i + 1
            end
        end
    end

    return tokens
end

-- Compare token content while allowing insignificant
-- trailing horizontal whitespace in line comments.
local function equivalent_tokens(a, b)
    if a.kind ~= b.kind then
        return false
    end

    if a.text == b.text then
        return true
    end

    if
        a.kind == "comment"
        and a.text:sub(1, 2) == "//"
        and b.text:sub(1, 2) == "//"
    then
        local left = a.text:gsub("[ \t]+$", "")
        local right = b.text:gsub("[ \t]+$", "")

        -- Do not normalize potentially significant
        -- whitespace following a continuation marker.
        if
            left:sub(-1) == "\\"
            or right:sub(-1) == "\\"
        then
            return false
        end

        return left == right
    end

    return false
end

-- Compare two previously extracted lexical token sequences.
function M.compare_tokens(before, after)
    local count = math.min(#before, #after)

    -- Identify the first differing token before
    -- checking the total number of tokens.
    for i = 1, count do
        if not equivalent_tokens(before[i], after[i]) then
            return false,
                string.format(
                    "Lexical token %d differs\n"
                        .. "  Token count: %d -> %d\n"
                        .. "  Original:  line %d, column %d\n"
                        .. "    Kind: %s\n"
                        .. "    Text: %q\n"
                        .. "  Formatted: line %d, column %d\n"
                        .. "    Kind: %s\n"
                        .. "    Text: %q",
                    i,
                    #before,
                    #after,
                    before[i].row + 1,
                    before[i].col + 1,
                    before[i].kind,
                    before[i].text,
                    after[i].row + 1,
                    after[i].col + 1,
                    after[i].kind,
                    after[i].text
                )
        end
    end

    if #before ~= #after then
        return false,
            string.format(
                "Lexical token count changed: %d -> %d\n" .. "First unmatched token index: %d",
                #before,
                #after,
                count + 1
            )
    end

    return true
end

-- Extract positioned tokens from both sources.
-- Preserve source-specific lexical error diagnostics.
function M.get_token_pair(original, formatted)
    local before, before_error = M.get_positioned_tokens(original)

    if not before then
        return nil, nil, "Original source: " .. before_error
    end

    local after, after_error = M.get_positioned_tokens(formatted)

    if not after then
        return nil, nil, "Formatted source: " .. after_error
    end

    return before, after
end

-- Verify lexical equivalence between two sources.
function M.verify(original, formatted)
    local before, after, reason = M.get_token_pair(original, formatted)

    if not before then
        return false, reason
    end

    return M.compare_tokens(before, after)
end

-- Return the zero-based byte offset of each line.
function M.get_line_offsets(source)
    local offsets = { 0 }

    for position in source:gmatch("()\n") do
        offsets[#offsets + 1] = position
    end

    return offsets
end

-- Convert a zero-based byte offset into
-- a zero-based row and column.
function M.byte_to_position(offsets, byte)
    local low = 1
    local high = #offsets

    while low <= high do
        local mid = math.floor((low + high) / 2)

        if offsets[mid] <= byte then
            low = mid + 1
        else
            high = mid - 1
        end
    end

    local row = math.max(high, 1)

    return row - 1, byte - offsets[row]
end

-- Begin a temporary lexical cache scope.
-- Return the previous cache to support nested scopes.
function M.begin_cache()
    local previous = active_cache

    active_cache = {}

    return previous
end

-- End the current cache scope and restore
-- the previous cache, if one existed.
function M.end_cache(previous)
    active_cache = previous
end

-- Determine whether caching is currently active.
function M.cache_is_active()
    return active_cache ~= nil
end

-- Add source positions to lexical tokens.
--
-- When a cache scope is active, returned token
-- arrays and token fields must be treated as read-only.
function M.get_positioned_tokens(source)
    if active_cache then
        local cached = active_cache[source]

        if cached then
            return cached.tokens, cached.error
        end
    end

    local tokens, err = M.tokenize(source)

    if not tokens then
        -- Cache lexical failures as well as
        -- successful analyses.
        if active_cache then
            active_cache[source] = {
                error = err,
            }
        end

        return nil, err
    end

    local offsets = M.get_line_offsets(source)

    for _, token in ipairs(tokens) do
        token.row, token.col = M.byte_to_position(offsets, token.start_byte)

        token.end_row, token.end_col = M.byte_to_position(offsets, token.end_byte)
    end

    -- Store only fully initialized token arrays.
    if active_cache then
        active_cache[source] = {
            tokens = tokens,
        }
    end

    return tokens
end

-- Establish a positional correspondence between
-- equivalent lexical token sequences.
function M.map_tokens(original, formatted)
    local before, after, reason = M.get_token_pair(original, formatted)

    if not before then
        return nil, reason
    end

    local valid, comparison_error = M.compare_tokens(before, after)

    if not valid then
        return nil, comparison_error
    end

    local mapping = {}

    for i = 1, #before do
        mapping[i] = {
            original = before[i],
            formatted = after[i],
        }
    end

    return mapping
end

return M
