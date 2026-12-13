local M = {}

local lexer = require("configs.openfoam-lexer")

local line_sensitive = {
    __LINE__ = true,
    __builtin_LINE = true,
}

local column_sensitive = {
    __builtin_COLUMN = true,
    __builtin_source_location = true,
}

-- Identify explicitly recognizable
-- source-position-sensitive constructs.
function M.get_sensitive_tokens(source)
    local tokens, err = lexer.get_positioned_tokens(source)

    if not tokens then
        return nil, err
    end

    local sensitive = {}

    for i, token in ipairs(tokens) do
        local mode = nil

        if token.kind == "identifier" then
            if line_sensitive[token.text] then
                mode = "line"
            elseif column_sensitive[token.text] then
                mode = "column"
            elseif token.text == "source_location" then
                -- Protect explicit references to source_location.
                mode = "column"
            elseif token.text == "current" then
                -- Conservatively protect current() calls.
                mode = "column"
            end
        end

        if mode then
            sensitive[#sensitive + 1] = {
                name = token.text,
                index = i,
                row = token.row,
                col = token.col,
                mode = mode,
                end_row = token.end_row,
                end_col = token.end_col,
            }
        end
    end

    return sensitive
end

-- Detect explicit preprocessor line-control directives.
function M.has_line_directives(source)
    local tokens, err = lexer.get_positioned_tokens(source)

    if not tokens then
        return nil, err
    end

    for i, token in ipairs(tokens) do
        if token.text == "#" or token.text == "%:" then
            local next_index = i + 1

            -- Ignore comments between the
            -- directive marker and its name.
            while tokens[next_index] and tokens[next_index].kind == "comment" do
                next_index = next_index + 1
            end

            local following = tokens[next_index]

            if following and following.row == token.row then
                -- Standard #line directive.
                if following.text == "line" then
                    return true
                end

                -- Numeric preprocessor line marker.
                if following.text:match("^%d") then
                    return true
                end
            end
        end
    end

    return false
end

-- Verify explicitly recognizable source positions.
function M.verify(original, formatted)
    if original == formatted then
        return true
    end

    -- Do not modify sources containing explicit
    -- logical line-number control directives.
    local has_directives, directive_error = M.has_line_directives(original)

    if has_directives == nil then
        return false, directive_error
    end

    if has_directives then
        return false, "Source contains a line-control directive"
    end

    has_directives, directive_error = M.has_line_directives(formatted)

    if has_directives == nil then
        return false, directive_error
    end

    if has_directives then
        return false, "Formatted source contains a line-control directive"
    end

    local before, before_error = M.get_sensitive_tokens(original)

    if not before then
        return false, before_error
    end

    local after, after_error = M.get_sensitive_tokens(formatted)

    if not after then
        return false, after_error
    end

    if #before ~= #after then
        return false, "Source-sensitive token count differs"
    end

    for i = 1, #before do
        local a = before[i]
        local b = after[i]

        if a.name ~= b.name or a.index ~= b.index or a.mode ~= b.mode then
            return false, "Source-sensitive token mapping differs"
        end

        if a.row ~= b.row or (a.mode == "column" and a.col ~= b.col) then
            return false,
                string.format(
                    "Source position changed: %s"
                        .. "\n  Original:  line %d, column %d"
                        .. "\n  Formatted: line %d, column %d",
                    a.name,
                    a.row + 1,
                    a.col + 1,
                    b.row + 1,
                    b.col + 1
                )
        end
    end

    return true
end

return M
