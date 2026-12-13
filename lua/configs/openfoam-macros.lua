local M = {}

local lexer = require("configs.openfoam-lexer")

local cached_inventory = nil

-- Additional macro names supplied by the user.
M.additional_macros = {}

-- Return the location of the bundled inventory.
function M.get_inventory_path()
    return vim.fn.stdpath("config") .. "/formatters/openfoam-macros.txt"
end

-- Load and cache the bundled macro inventory.
function M.load_inventory()
    if cached_inventory then
        return cached_inventory
    end

    local filename = M.get_inventory_path()

    local file, err = io.open(filename, "rb")

    if not file then
        error("Cannot load OpenFOAM macro inventory: " .. filename .. "\n" .. tostring(err))
    end

    local names = {}

    for line in file:lines() do
        local name = line:match("^%s*([%a_][%w_]*)%s*$")

        if name then
            names[name] = true
        end
    end

    file:close()

    if next(names) == nil then
        error("OpenFOAM macro inventory is empty: " .. filename)
    end

    cached_inventory = names

    return cached_inventory
end

-- Invalidate the cached inventory.
function M.clear_cache()
    cached_inventory = nil
end

-- Discover function-like macros defined
-- within the current source file.
function M.discover_local_macros(source)
    local names = {}

    -- Normalize Windows line endings.
    source = source:gsub("\r\n", "\n")

    -- Perform preprocessor line splicing.
    source = source:gsub("\\\n", "")

    for line in (source .. "\n"):gmatch("(.-)\n") do
        local name = line:match("^[ \t]*#[ \t]*define[ \t]+" .. "([%a_][%w_]*)%(")

        if name then
            names[name] = true
        end
    end

    return names
end

-- Combine bundled, local and user-defined macros.
function M.get_macro_names(source)
    local names = {}

    -- Copy the cached inventory rather than
    -- modifying the cached table directly.
    for name in pairs(M.load_inventory()) do
        names[name] = true
    end

    -- Include macros defined in the current file.
    if source then
        for name in pairs(M.discover_local_macros(source)) do
            names[name] = true
        end
    end

    -- Include explicitly configured macros.
    for _, name in ipairs(M.additional_macros) do
        names[name] = true
    end

    return names
end

-- Locate potential function-like macro invocations
-- using independent lexical tokens.
function M.get_invocations(source, names)
    names = names or M.get_macro_names(source)

    local tokens, err = lexer.get_positioned_tokens(source)

    if not tokens then
        return nil, err
    end

    local invocations = {}

    for i, token in ipairs(tokens) do
        if token.kind == "identifier" and names[token.text] then
            local opening_index = i + 1

            -- Comments between the macro name
            -- and opening parenthesis are allowed.
            while tokens[opening_index] and tokens[opening_index].kind == "comment" do
                opening_index = opening_index + 1
            end

            local opening = tokens[opening_index]

            if opening and opening.text == "(" then
                local depth = 0
                local closing_index = nil

                for j = opening_index, #tokens do
                    local current = tokens[j]

                    if current.text == "(" then
                        depth = depth + 1
                    elseif current.text == ")" then
                        depth = depth - 1

                        if depth == 0 then
                            closing_index = j
                            break
                        end
                    end
                end

                if not closing_index then
                    return nil,
                        string.format(
                            "Unbalanced macro invocation %s" .. " at line %d, column %d",
                            token.text,
                            token.row + 1,
                            token.col + 1
                        )
                end

                local closing = tokens[closing_index]

                local arguments = source:sub(opening.end_byte + 1, closing.start_byte)

                invocations[#invocations + 1] = {
                    name = token.text,

                    row = token.row,
                    col = token.col,

                    first_token = i,
                    opening_token = opening_index,
                    closing_token = closing_index,

                    start_byte = token.start_byte,
                    end_byte = closing.end_byte,

                    arguments = arguments,
                }
            end
        end
    end

    return invocations
end

-- Normalize macro argument whitespace while
-- preserving its potential stringification.
function M.normalize_arguments(source)
    local tokens, err = lexer.get_positioned_tokens(source)

    if not tokens then
        return nil, err
    end

    local parts = {}

    local previous_end = nil
    local pending_space = false

    for _, token in ipairs(tokens) do
        if token.kind == "comment" then
            -- During preprocessing, comments
            -- are replaced by whitespace.
            pending_space = true
        else
            if previous_end then
                local gap = source:sub(previous_end + 1, token.start_byte)

                if pending_space or #gap > 0 then
                    parts[#parts + 1] = " "
                end
            end

            -- Preserve token contents exactly,
            -- including string and character literals.
            parts[#parts + 1] = token.text

            previous_end = token.end_byte
            pending_space = false
        end
    end

    return table.concat(parts)
end

-- Verify that formatting preserves the
-- stringification of recognized macro arguments.
function M.verify(original, formatted)
    if original == formatted then
        return true
    end

    -- Use the same macro inventory for both
    -- versions of the source.
    local names = M.get_macro_names(original)

    -- Conservatively include local definitions
    -- discovered in the formatted source as well.
    for name in pairs(M.discover_local_macros(formatted)) do
        names[name] = true
    end

    local before, before_error = M.get_invocations(original, names)

    if not before then
        return false, "Original macro extraction failed:\n" .. tostring(before_error)
    end

    local after, after_error = M.get_invocations(formatted, names)

    if not after then
        return false, "Formatted macro extraction failed:\n" .. tostring(after_error)
    end

    if #before ~= #after then
        return false,
            string.format(
                "Macro invocation count differs" .. "\n  Original:  %d" .. "\n  Formatted: %d",
                #before,
                #after
            )
    end

    for i = 1, #before do
        local a = before[i]
        local b = after[i]

        if a.name ~= b.name then
            return false,
                string.format(
                    "Macro invocation %d differs" .. "\n  Original:  %s" .. "\n  Formatted: %s",
                    i,
                    a.name,
                    b.name
                )
        end

        -- Avoid unnecessary lexical analysis
        -- when the arguments are identical.
        if a.arguments ~= b.arguments then
            local normalized_a, error_a = M.normalize_arguments(a.arguments)

            if not normalized_a then
                return false, "Cannot normalize original " .. a.name .. " arguments:\n" .. tostring(error_a)
            end

            local normalized_b, error_b = M.normalize_arguments(b.arguments)

            if not normalized_b then
                return false, "Cannot normalize formatted " .. b.name .. " arguments:\n" .. tostring(error_b)
            end

            if normalized_a ~= normalized_b then
                return false,
                    string.format(
                        "Macro arguments differ: %s"
                            .. "\n  Original:  line %d, column %d"
                            .. "\n    %q"
                            .. "\n  Formatted: line %d, column %d"
                            .. "\n    %q",
                        a.name,
                        a.row + 1,
                        a.col + 1,
                        normalized_a,
                        b.row + 1,
                        b.col + 1,
                        normalized_b
                    )
            end
        end
    end

    return true
end

-- Restore original macro arguments when formatting
-- changes their potential stringification.
function M.restore_arguments(original, formatted)
    if original == formatted then
        return formatted
    end

    -- Restoration is only permitted when the
    -- lexical token sequence has been preserved.
    local valid, reason = lexer.verify(original, formatted)

    if not valid then
        return formatted, reason
    end

    local names = M.get_macro_names(original)

    local before, before_error = M.get_invocations(original, names)

    if not before then
        return formatted, before_error
    end

    local after, after_error = M.get_invocations(formatted, names)

    if not after then
        return formatted, after_error
    end

    if #before ~= #after then
        return formatted, "Cannot restore macro arguments: " .. "invocation count differs"
    end

    local tokens, token_error = lexer.get_positioned_tokens(formatted)

    if not tokens then
        return formatted, token_error
    end

    local edits = {}

    for i = 1, #before do
        local a = before[i]
        local b = after[i]

        -- Confirm that both invocations correspond
        -- to exactly the same lexical tokens.
        if
            a.name ~= b.name
            or a.first_token ~= b.first_token
            or a.opening_token ~= b.opening_token
            or a.closing_token ~= b.closing_token
        then
            return formatted, "Cannot restore macro arguments: " .. "invocation mapping differs"
        end

        if a.arguments ~= b.arguments then
            local normalized_a, error_a = M.normalize_arguments(a.arguments)

            if normalized_a == nil then
                return formatted, error_a
            end

            local normalized_b, error_b = M.normalize_arguments(b.arguments)

            if normalized_b == nil then
                return formatted, error_b
            end

            if normalized_a ~= normalized_b then
                local opening = tokens[b.opening_token]

                local closing = tokens[b.closing_token]

                edits[#edits + 1] = {
                    first = opening.end_byte,
                    last = closing.start_byte,
                    text = a.arguments,
                }
            end
        end
    end

    -- Sort outer invocations before nested ones.
    table.sort(edits, function(a, b)
        if a.first == b.first then
            return a.last > b.last
        end

        return a.first < b.first
    end)

    -- An outer invocation already contains all
    -- its nested invocation arguments.
    local selected = {}

    for _, edit in ipairs(edits) do
        local previous = selected[#selected]

        if not previous or edit.first >= previous.last then
            selected[#selected + 1] = edit
        elseif edit.last > previous.last then
            return formatted, "Overlapping macro restoration ranges"
        end
    end

    -- Apply edits in reverse byte order to avoid
    -- invalidating the remaining byte positions.
    local output = formatted

    for i = #selected, 1, -1 do
        local edit = selected[i]

        output = output:sub(1, edit.first) .. edit.text .. output:sub(edit.last + 1)
    end

    -- Verify lexical preservation after restoration.
    valid, reason = lexer.verify(original, output)

    if not valid then
        return formatted, reason
    end

    -- Verify all macro arguments after restoration.
    valid, reason = M.verify(original, output)

    if not valid then
        return formatted, reason
    end

    return output
end

return M
