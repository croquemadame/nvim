local M = {}

local macros = require("configs.openfoam-macros")
local positions = require("configs.openfoam-positions")
local lexer = require("configs.openfoam-lexer")
local treesitter = require("configs.openfoam-treesitter")

-- Move opening parentheses of multiline argument
-- and parameter lists onto their own lines.
function M.format_parentheses(source)
    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    local edits = {}

    local function visit(node)
        local kind = node:type()

        if kind == "argument_list" or kind == "parameter_list" then
            local sr, sc, er, _ = node:range()

            if er > sr then
                local line = lines[sr + 1]

                local before = line:sub(1, sc)
                local after = line:sub(sc + 1)

                -- Only move parentheses that terminate
                -- their current line.
                if before:match("%S") and after:match("^%(%s*$") then
                    local indent = line:match("^%s*")

                    table.insert(edits, {
                        row = sr + 1,
                        col = sc,
                        indent = indent,
                    })
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    -- Apply edits from bottom to top so that the
    -- original Tree-sitter positions remain valid.
    table.sort(edits, function(a, b)
        if a.row == b.row then
            return a.col > b.col
        end

        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        local line = lines[edit.row]

        lines[edit.row] = line:sub(1, edit.col):gsub("%s+$", "")

        table.insert(lines, edit.row + 1, edit.indent .. line:sub(edit.col + 1))
    end

    return table.concat(lines, "\n")
end

-- Indent include directives according to their
-- enclosing C++ compound statement.
function M.format_includes(source)
    -- Skip traversal when no include directives may exist.
    if not source:find("include", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    local function visit(node)
        if node:type() == "preproc_include" then
            local sr, _, _, _ = node:range()

            -- Find the nearest enclosing C++ block.
            local parent = node:parent()

            while parent do
                if parent:type() == "compound_statement" then
                    break
                end

                parent = parent:parent()
            end

            if parent then
                local pr, _, _, _ = parent:range()

                local parent_indent = lines[pr + 1]:match("^%s*")

                local indent = parent_indent .. "    "

                lines[sr + 1] = indent .. lines[sr + 1]:gsub("^%s*", "")
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    return table.concat(lines, "\n")
end

-- Determine the minimum indentation of non-empty
-- lines in the original source.
function M.get_base_indent(source)
    local minimum = nil

    for _, line in
        ipairs(vim.split(source, "\n", {
            plain = true,
        }))
    do
        if line:match("%S") then
            local indent = line:match("^ *")

            if minimum == nil or #indent < minimum then
                minimum = #indent
            end

            if minimum == 0 then
                break
            end
        end
    end

    return minimum or 0
end

-- Restore the original indentation level after
-- clang-format and OpenFOAM-specific processing.
function M.restore_base_indent(source, target_indent)
    local current_indent = M.get_base_indent(source)
    local offset = target_indent - current_indent

    if offset == 0 then
        return source
    end

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    for i, line in ipairs(lines) do
        if line:match("%S") then
            if offset > 0 then
                lines[i] = string.rep(" ", offset) .. line
            else
                lines[i] = line:sub(-offset + 1)
            end
        end
    end

    return table.concat(lines, "\n")
end

-- Remove spaces around binary multiplication
-- and division operators.
function M.format_binary_operators(source)
    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    local edits = {}

    local function visit(node)
        if node:type() == "binary_expression" then
            local operator = node:field("operator")[1]

            if operator then
                local op = operator:type()

                if op == "*" or op == "/" then
                    local sr, sc, er, ec = operator:range()

                    if sr == er then
                        local line = lines[sr + 1]

                        local before = line:sub(1, sc)
                        local after = line:sub(ec + 1)

                        -- Only remove horizontal whitespace.
                        local left = before:match("[ \t]*$")

                        local right = after:match("^[ \t]*")

                        local start_col = sc - #left
                        local end_col = ec + #right

                        -- Be conservative around other
                        -- operators and comment delimiters.
                        local lhs = line:sub(start_col, start_col)

                        local rhs = line:sub(end_col + 1, end_col + 1)

                        local unsafe = lhs == "/" or lhs == "*" or rhs == "/" or rhs == "*"

                        if not unsafe and (#left > 0 or #right > 0) then
                            table.insert(edits, {
                                row = sr + 1,
                                start_col = start_col,
                                end_col = end_col,
                                replacement = op,
                            })
                        end
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    -- Apply edits in reverse source order.
    table.sort(edits, function(a, b)
        if a.row == b.row then
            return a.start_col > b.start_col
        end

        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        local line = lines[edit.row]

        lines[edit.row] = line:sub(1, edit.start_col) .. edit.replacement .. line:sub(edit.end_col + 1)
    end

    return table.concat(lines, "\n")
end

-- Apply OpenFOAM stream insertion spacing.
function M.format_streams(source)
    -- Skip traversal when no stream insertion operators exist.
    if not source:find("<<", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    local streams = {
        Info = true,
        Pout = true,
        Perr = true,
        Sout = true,
        Serr = true,
        ["Foam::Info"] = true,
        ["Foam::Pout"] = true,
        ["Foam::Perr"] = true,
        ["Foam::Sout"] = true,
        ["Foam::Serr"] = true,
    }

    local edits = {}

    local function visit(node)
        if node:type() == "binary_expression" then
            local operator = node:field("operator")[1]
            local left = node:field("left")[1]

            if operator and operator:type() == "<<" and left then
                local lhs = vim.treesitter.get_node_text(left, source)

                if streams[lhs] then
                    local sr, sc = operator:range()
                    local _, _, lr, lc = left:range()

                    -- Only modify whitespace on the
                    -- same line as the stream identifier.
                    if lr == sr then
                        local line = lines[sr + 1]
                        local gap = line:sub(lc + 1, sc)

                        if gap:match("^[ \t]+$") then
                            table.insert(edits, {
                                row = sr + 1,
                                start_col = lc,
                                end_col = sc,
                            })
                        end
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    table.sort(edits, function(a, b)
        if a.row == b.row then
            return a.start_col > b.start_col
        end

        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        local line = lines[edit.row]

        lines[edit.row] = line:sub(1, edit.start_col) .. line:sub(edit.end_col + 1)
    end

    return table.concat(lines, "\n")
end

-- Align multiline finite-volume equations.
function M.format_equations(source)
    -- Skip traversal when no finite-volume operators exist.
    if not source:find("fvm::", 1, true) and not source:find("fvc::", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    local edits = {}

    -- Collect additive operators belonging to
    -- the outer expression, without descending
    -- into nested function calls.
    local function collect_operators(node, operators)
        if not node or node:type() ~= "binary_expression" then
            return
        end

        local operator = node:field("operator")[1]
        local left = node:field("left")[1]
        local right = node:field("right")[1]

        if not operator then
            return
        end

        local op = operator:type()

        if op == "+" or op == "-" or op == "==" then
            collect_operators(left, operators)

            table.insert(operators, operator)

            collect_operators(right, operators)
        end
    end

    local function visit(node)
        if node:type() == "argument_list" then
            local sr, _, er, _ = node:range()

            if er > sr then
                for child in node:iter_children() do
                    if child:type() == "binary_expression" then
                        local text = vim.treesitter.get_node_text(child, source)

                        if text:find("fvm::", 1, true) or text:find("fvc::", 1, true) then
                            local row, col = child:range()

                            local first_line = lines[row + 1]

                            local indent = #first_line:match("^ *")

                            -- Only handle expressions that
                            -- begin on their own line.
                            if col == indent and indent >= 3 then
                                local operators = {}

                                collect_operators(child, operators)

                                for _, operator in ipairs(operators) do
                                    local r, c, _, ec = operator:range()

                                    local line = lines[r + 1]
                                    local before = line:sub(1, c)

                                    -- Only handle operators
                                    -- beginning a new line.
                                    if before:match("^ *$") then
                                        local op = operator:type()

                                        local rest = line:sub(ec + 1):gsub("^[ \t]*", "")

                                        if op == "==" then
                                            local replacement = string.rep(" ", indent - 3) .. "=="

                                            if rest ~= "" then
                                                replacement = replacement .. "\n" .. string.rep(" ", indent) .. rest
                                            end

                                            edits[r + 1] = replacement
                                        elseif rest ~= "" then
                                            edits[r + 1] = string.rep(" ", indent - 2) .. op .. " " .. rest
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    -- Line replacements may contain newlines.
    -- Apply them only after traversing the tree.
    for row, replacement in pairs(edits) do
        lines[row] = replacement
    end

    return table.concat(lines, "\n")
end

-- Locate Mason's clang-format executable.
function M.get_clang_format()
    local executable = vim.fn.stdpath("data") .. "/mason/bin/clang-format"

    if vim.fn.executable(executable) ~= 1 then
        error("Mason clang-format is not installed")
    end

    return executable
end

-- Locate the bundled OpenFOAM formatting profile.
function M.get_style_file()
    local style = vim.fn.stdpath("config") .. "/formatters/openfoam.clang-format"

    if vim.fn.filereadable(style) ~= 1 then
        error("OpenFOAM formatting profile not found")
    end

    return style
end

-- Run Mason's clang-format.
function M.run_clang_format(source, filename)
    local executable = M.get_clang_format()
    local style = M.get_style_file()

    local result = vim.system({
        executable,
        "--style=file:" .. style,
        "--assume-filename=" .. (filename or "source.C"),
    }, {
        stdin = source,
        text = true,
    }):wait(10000)

    if result.code ~= 0 then
        error("clang-format failed:\n" .. (result.stderr or ""))
    end

    return result.stdout
end

-- Detect unsupported raw string literals without
-- rejecting ordinary strings containing R".
function M.has_raw_string_literals(source)
    -- Fast path: all standard raw string prefixes
    -- contain the character sequence R".
    if not source:find('R"', 1, true) then
        return false
    end

    local lexer = require("configs.openfoam-lexer")

    local tokens, reason = lexer.get_positioned_tokens(source)

    if not tokens then
        if reason == "Unsupported raw string literal" then
            return true
        end

        -- Other lexical failures are also treated
        -- conservatively.
        return nil, reason
    end

    return false
end

-- Determine whether the source contains constructs
-- that are not currently supported by the formatter.
function M.get_skip_reason(source)
    if not source:match("%S") then
        return "Empty or whitespace-only source"
    end

    if source:find("clang%-format%s+off") then
        return "Protected clang-format region"
    end

    if M.has_line_continuations(source) then
        return "Preprocessor line continuation"
    end

    local has_raw_strings, lexical_error = M.has_raw_string_literals(source)

    if has_raw_strings then
        return "Unsupported raw string literal"
    end

    if lexical_error then
        return "Lexical screening failed: " .. tostring(lexical_error)
    end

    return nil
end

-- Complete OpenFOAM formatting pipeline.
local function format_impl(source, filename)
    local skip_reason = M.get_skip_reason(source)

    if skip_reason then
        io.stderr:write(
            "OpenFOAM formatter: skipped " .. (filename or "<buffer>") .. "\n" .. "  Reason: " .. skip_reason .. "\n"
        )

        return source
    end

    local base_indent = M.get_base_indent(source)

    local output = M.run_clang_format(source, filename)

    output = M.format_parentheses(output)
    output = M.format_control_parentheses(output)
    output = M.format_logical_operators(output)
    output = M.format_colons(output)
    output = M.format_template_brackets(output)
    output = M.format_includes(output)
    output = M.format_binary_operators(output)
    output = M.format_streams(output)
    output = M.format_stream_continuations(output)
    output = M.join_short_streams(output)
    output = M.format_equations(output)
    output = M.format_equation_operands(output)

    output = M.restore_base_indent(output, base_indent)

    -- Restore OpenFOAM's logical class indentation.
    local restored, restore_error = M.restore_class_layout(source, output)

    if restore_error then
        io.stderr:write(
            "OpenFOAM class layout restoration: " .. (filename or "<buffer>") .. "\n" .. tostring(restore_error) .. "\n"
        )
    end

    output = restored

    -- stringification was changed by formatting.
    local macro_restored, macro_restore_error = macros.restore_arguments(source, output)

    if macro_restore_error then
        io.stderr:write(
            "OpenFOAM formatter: macro restoration failed for "
                .. (filename or "<buffer>")
                .. "\n"
                .. tostring(macro_restore_error)
                .. "\n"
        )

        return source, macro_restore_error
    end

    output = macro_restored

    -- Mandatory final lexical verification.
    local valid, reason = M.verify_tokens(source, output)

    if not valid then
        io.stderr:write(
            "OpenFOAM formatter: rejected formatting of "
                .. (filename or "<buffer>")
                .. "\n"
                .. tostring(reason)
                .. "\n"
        )

        return source, reason
    end

    -- Mandatory preprocessor directive verification.
    valid, reason = M.verify_preprocessor_directives(source, output)

    if not valid then
        io.stderr:write(
            "OpenFOAM formatter: rejected formatting of "
                .. (filename or "<buffer>")
                .. "\n"
                .. tostring(reason)
                .. "\n"
        )

        return source, reason
    end

    -- Mandatory macro argument verification.
    valid, reason = macros.verify(source, output)

    if not valid then
        io.stderr:write(
            "OpenFOAM formatter: rejected formatting of "
                .. (filename or "<buffer>")
                .. "\n"
                .. tostring(reason)
                .. "\n"
        )

        return source, reason
    end

    -- Mandatory source-position verification.
    valid, reason = positions.verify(source, output)

    if not valid then
        io.stderr:write(
            "OpenFOAM formatter: rejected formatting of "
                .. (filename or "<buffer>")
                .. "\n"
                .. tostring(reason)
                .. "\n"
        )

        return source, reason
    end

    -- Mandatory final line-continuation verification.
    if M.has_line_continuations(output) then
        local reason = "Formatted source contains an unsupported line continuation"

        io.stderr:write(
            "OpenFOAM formatter: rejected formatting of " .. (filename or "<buffer>") .. "\n" .. reason .. "\n"
        )

        return source, reason
    end

    return output
end

-- Execute a complete formatting pass within
-- temporary lexical and syntax-tree cache scopes.
function M.format(source, filename)
    local previous_lexer_cache = lexer.begin_cache()
    local previous_tree_cache = treesitter.begin_cache()

    local ok, output, reason = pcall(format_impl, source, filename)

    -- Release both temporary caches, including
    -- after unexpected execution errors.
    treesitter.end_cache(previous_tree_cache)
    lexer.end_cache(previous_lexer_cache)

    if not ok then
        error(output, 0)
    end

    return output, reason
end

-- Detect potentially significant preprocessing
-- line continuations while allowing standard
-- OpenFOAM documentation banners.
function M.has_line_continuations(source)
    local normalized = source:gsub("\r\n", "\n")

    local candidates = {}
    local row = 0

    -- Inspect physical source lines.
    for line in normalized:gmatch("(.-)\n") do
        if line:match("\\[ \t]*$") then
            -- Potential OpenFOAM banner opening.
            -- Allow whitespace before the backslash.
            if line:match("^[ \t]*/%*%-+%*[ \t]*\\$") then
                candidates[row] = true
            else
                return true
            end
        end

        row = row + 1
    end

    -- Fast path: no continuations.
    if next(candidates) == nil then
        return false
    end

    -- Verify potential banners using the
    -- independent lexical scanner.
    local lexer = require("configs.openfoam-lexer")

    local tokens, err = lexer.get_positioned_tokens(normalized)

    if not tokens then
        return true
    end

    for _, token in ipairs(tokens) do
        if token.kind == "comment" and candidates[token.row] then
            local text = token.text

            local valid_opening = text:match("^/%*%-+%*[ \t]*\\\n")

            local valid_closing = text:match("\n[ \t]*\\%*%-+%*/$")

            if valid_opening and valid_closing then
                -- Recognize the copyright banner.
                local copyright_banner = token.row == 0 and text:match("^/%*%-+%*[ \t]*\\\n[ \t]*=+")

                -- Extract the title of a three-line
                -- documentation banner.
                local title = text:match("^/%*%-+%*[ \t]*\\\n" .. "([^\n]+)\n" .. "[ \t]*\\%*%-+%*/$")

                local documentation_banner = false

                if title then
                    -- Remove surrounding whitespace.
                    title = vim.trim(title)

                    -- Normalize internal whitespace.
                    title = title:gsub("[ \t]+", " ")

                    -- Recognize standard class and
                    -- namespace documentation titles.
                    documentation_banner = title:match("^Class [%w_:]+ Declaration$") ~= nil
                        or title:match("^Namespace [%w_:]+ Declaration$") ~= nil
                        or title:match("^Namespace [%w_:]+ functions Declaration$") ~= nil
                        or title:match("^Namespace [%w_:]+ [Ff]unctions$") ~= nil
                end

                if copyright_banner or documentation_banner then
                    candidates[token.row] = nil
                end
            end
        end
    end

    -- Any unrecognized candidate is unsafe.
    return next(candidates) ~= nil
end

-- Join short stream statements unnecessarily
-- split by clang-format.
function M.join_short_streams(source)
    -- Skip traversal when no stream insertion operators exist.
    if not source:find("<<", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", {
        plain = true,
    })

    local streams = {
        Info = true,
        Pout = true,
        Perr = true,
        Sout = true,
        Serr = true,
        ["Foam::Info"] = true,
        ["Foam::Pout"] = true,
        ["Foam::Perr"] = true,
        ["Foam::Sout"] = true,
        ["Foam::Serr"] = true,
    }

    local terminators = {
        endl = true,
        nl = true,
        ["Foam::endl"] = true,
        ["Foam::nl"] = true,
    }

    local edits = {}

    -- Identify the initial operand of a
    -- stream insertion chain.
    local function first_operand(node)
        while node and node:type() == "binary_expression" do
            local operator = node:field("operator")[1]

            if not operator or operator:type() ~= "<<" then
                return nil
            end

            node = node:field("left")[1]
        end

        return node
    end

    local function visit(node)
        if node:type() == "expression_statement" then
            local sr, _, er, ec = node:range()

            -- Only consider two-line statements.
            if er == sr + 1 then
                local expression = node:named_child(0)
                -- Handle Tree-sitter's error-recovery wrapper
                -- around standalone stream expressions.
                if expression and expression:type() == "parameter_pack_expansion" then
                    local last_child = expression:child(expression:child_count() - 1)

                    if last_child and last_child:type() == "..." and last_child:missing() then
                        expression = expression:field("pattern")[1]
                    end
                end

                if expression and expression:type() == "binary_expression" then
                    local operator = expression:field("operator")[1]

                    local right = expression:field("right")[1]

                    local first = first_operand(expression)

                    if operator and operator:type() == "<<" and right and first then
                        local stream = vim.treesitter.get_node_text(first, source)

                        local terminator = vim.treesitter.get_node_text(right, source)

                        local op_row, op_col = operator:range()

                        local first_line = lines[sr + 1]
                        local second_line = lines[er + 1]

                        local prefix = second_line:sub(1, op_col)

                        if
                            streams[stream]
                            and terminators[terminator]
                            and op_row == er
                            and prefix:match("^[ \t]*$")
                            and not first_line:find("//", 1, true)
                            and not first_line:find("/*", 1, true)
                            and second_line:sub(ec + 1):match("^[ \t]*$")
                        then
                            local joined = first_line:gsub("[ \t]+$", "") .. " " .. second_line:gsub("^[ \t]+", "")

                            if #joined <= 80 then
                                table.insert(edits, {
                                    row = sr + 1,
                                    text = joined,
                                })
                            end
                        end
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    -- Apply edits from bottom to top.
    table.sort(edits, function(a, b)
        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        lines[edit.row] = edit.text
        table.remove(lines, edit.row + 1)
    end

    return table.concat(lines, "\n")
end

-- Extract source tokens using Tree-sitter.
--
-- Ignore whitespace between tokens, but preserve
-- token contents, comments and string literals.
function M.get_tokens(source)
    local root = treesitter.get_root(source)

    local tokens = {}
    local cursor = 0

    -- Preserve any non-whitespace text that was
    -- not represented by a syntax-tree node.
    local function collect_gap(start_byte)
        if start_byte > cursor then
            local gap = source:sub(cursor + 1, start_byte)

            for text in gap:gmatch("%S+") do
                table.insert(tokens, {
                    kind = "unparsed",
                    text = text,
                })
            end
        end
    end

    local function visit(node)
        -- Ignore synthetic missing tokens introduced
        -- by Tree-sitter's error recovery.
        if node:missing() then
            return
        end

        local kind = node:type()

        local preserve_whole = kind == "comment"
            or kind == "string_literal"
            or kind == "raw_string_literal"
            or kind == "char_literal"
            or kind == "system_lib_string"

        if preserve_whole or node:child_count() == 0 then
            local _, _, start_byte = node:start()

            local _, _, end_byte = node:end_()

            if end_byte > start_byte then
                collect_gap(start_byte)

                table.insert(tokens, {
                    kind = kind,
                    text = source:sub(start_byte + 1, end_byte),
                })

                cursor = end_byte
            end

            return
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)
    collect_gap(#source)

    return tokens
end

-- Independent lexical verification.
function M.verify_tokens(original, formatted)
    local lexer = require("configs.openfoam-lexer")

    return lexer.verify(original, formatted)
end

-- Restore the logical indentation of OpenFOAM
-- class members and their associated comments.
function M.restore_class_layout(original, formatted)
    local lexer = require("configs.openfoam-lexer")

    local mapping, err = lexer.map_tokens(original, formatted)

    if not mapping then
        return formatted, err
    end

    local original_root = treesitter.get_root(original)
    local formatted_root = treesitter.get_root(formatted)

    local lines = vim.split(formatted, "\n", { plain = true })

    local original_lines = vim.split(original, "\n", { plain = true })

    local original_to_formatted = {}

    for _, entry in ipairs(mapping) do
        original_to_formatted[entry.original.start_byte] = entry.formatted
    end

    local formatted_members = {}
    local edits = {}

    -- Collect direct members of class and struct
    -- declaration lists in the formatted source.
    local function collect_formatted(node)
        if node:type() == "field_declaration_list" then
            for child in node:iter_children() do
                if child:named() then
                    local _, _, start_byte = child:start()

                    formatted_members[start_byte] = child
                end
            end
        end

        for child in node:iter_children() do
            collect_formatted(child)
        end
    end

    collect_formatted(formatted_root)

    -- Check that a node begins at the first
    -- non-whitespace position on its line.
    local function starts_line(line, col)
        return line and line:sub(1, col):match("^[ \t]*$")
    end

    local function collect_original(node)
        if node:type() == "field_declaration_list" then
            for child in node:iter_children() do
                if
                    child:named()
                    and child:type() ~= "access_specifier"
                    and not child:has_error()
                    and not child:type():match("^preproc")
                then
                    local sr, sc, sb = child:start()

                    local target = original_to_formatted[sb]

                    if target then
                        local formatted_node = formatted_members[target.start_byte]

                        if
                            formatted_node
                            and child:type() == formatted_node:type()
                            and starts_line(original_lines[sr + 1], sc)
                        then
                            local fr, fc, er, ec = formatted_node:range()

                            local delta = sc - fc

                            if ec == 0 then
                                er = er - 1
                            end

                            if delta ~= 0 and starts_line(lines[fr + 1], fc) then
                                edits[#edits + 1] = {
                                    first = fr + 1,
                                    last = er + 1,
                                    delta = delta,
                                }
                            end
                        end
                    end
                end
            end

            -- Do not separately process nested
            -- classes within this declaration list.
            -- Their layout will be handled later.
            return
        end

        for child in node:iter_children() do
            collect_original(child)
        end
    end

    collect_original(original_root)

    table.sort(edits, function(a, b)
        return a.first > b.first
    end)

    local occupied = {}

    for _, edit in ipairs(edits) do
        local safe = true

        for row = edit.first, edit.last do
            local line = lines[row]

            if occupied[row] then
                safe = false
                break
            end

            if line and line:match("%S") then
                local indent = #(line:match("^ *") or "")

                if line:match("^ *\t") or line:match("^%s*#") or indent + edit.delta < 0 then
                    safe = false
                    break
                end
            end
        end

        if safe then
            for row = edit.first, edit.last do
                local line = lines[row]

                if line and line:match("%S") then
                    local indent = #(line:match("^ *") or "")

                    lines[row] = string.rep(" ", indent + edit.delta) .. line:sub(indent + 1)
                end

                occupied[row] = true
            end
        end
    end

    local output = table.concat(lines, "\n")

    local valid, reason = lexer.verify(original, output)

    if not valid then
        return formatted, reason
    end

    return output
end

-- Place inheritance and constructor initializer
-- colons on their own lines.
function M.format_colons(source)
    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local edits = {}

    local function visit(node)
        local kind = node:type()

        if kind == "base_class_clause" or kind == "field_initializer_list" then
            local colon = node:child(0)

            if colon and colon:type() == ":" then
                local row, col = colon:range()

                local line = lines[row + 1]

                local prefix = line:sub(1, col)
                local suffix = line:sub(col + 2)

                -- Only move a colon attached to
                -- the end of a declaration line.
                if
                    prefix:match("%S")
                    and suffix:match("^[ \t]*$")
                    and not prefix:find("//", 1, true)
                    and not prefix:find("/*", 1, true)
                then
                    local indent = prefix:match("^ *") or ""

                    edits[#edits + 1] = {
                        row = row + 1,
                        text = prefix:gsub("[ \t]+$", "") .. "\n" .. indent .. ":",
                    }
                elseif prefix:match("^ *$") and suffix:match("^[ \t]*$") then
                    -- Align a standalone colon with its
                    -- enclosing declaration.
                    local parent = node:parent()

                    if parent then
                        local pr, pc = parent:range()

                        local declaration_line = lines[pr + 1]
                        local indent = declaration_line:match("^ *") or ""

                        -- Only use declarations that begin
                        -- at the first non-whitespace column.
                        if pc == #indent and pr < row then
                            if prefix ~= indent then
                                edits[#edits + 1] = {
                                    row = row + 1,
                                    text = indent .. ":",
                                }
                            end
                        end
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    table.sort(edits, function(a, b)
        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        lines[edit.row] = edit.text
    end

    return table.concat(lines, "\n")
end

-- Place opening angle brackets of multiline
-- template argument lists on their own lines.
function M.format_template_brackets(source)
    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local edits = {}

    local function visit(node)
        if node:type() == "template_argument_list" and not node:has_error() then
            local opening = node:child(0)
            local closing = node:child(node:child_count() - 1)

            if
                opening
                and closing
                and opening:type() == "<"
                and closing:type() == ">"
                and not opening:missing()
                and not closing:missing()
            then
                local sr, sc = opening:range()
                local er = closing:range()

                -- Only process multiline template
                -- argument lists.
                if er > sr then
                    local line = lines[sr + 1]

                    local prefix = line:sub(1, sc)
                    local suffix = line:sub(sc + 2)

                    -- Move an opening bracket only
                    -- when it terminates its line.
                    if
                        prefix:match("%S")
                        and suffix:match("^[ \t]*$")
                        and not prefix:find("//", 1, true)
                        and not prefix:find("/*", 1, true)
                        and not prefix:match("^%s*#")
                    then
                        local indent = prefix:match("^ *") or ""

                        edits[#edits + 1] = {
                            row = sr + 1,
                            text = prefix:gsub("[ \t]+$", "") .. "\n" .. indent .. "<",
                        }
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    table.sort(edits, function(a, b)
        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        lines[edit.row] = edit.text
    end

    return table.concat(lines, "\n")
end

-- Format multiline control conditions and
-- parenthesized return expressions.
function M.format_control_parentheses(source)
    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local edits = {}

    local function visit(node)
        local kind = node:type()
        local parent = node:parent()
        local parent_kind = parent and parent:type()

        local is_condition = kind == "condition_clause"
            and (parent_kind == "if_statement" or parent_kind == "while_statement" or parent_kind == "switch_statement")

        local is_return = kind == "parenthesized_expression" and parent_kind == "return_statement"

        if (is_condition or is_return) and not node:has_error() then
            local opening = node:child(0)
            local closing = node:child(node:child_count() - 1)

            if
                opening
                and closing
                and opening:type() == "("
                and closing:type() == ")"
                and not opening:missing()
                and not closing:missing()
            then
                local sr, sc = opening:range()
                local er, ec = closing:range()

                if er > sr then
                    local first_line = lines[sr + 1]
                    local last_line = lines[er + 1]

                    local indent = first_line:match("^ *") or ""

                    local open_prefix = first_line:sub(1, sc)

                    local open_suffix = first_line:sub(sc + 2)

                    local close_prefix = last_line:sub(1, ec)

                    local close_suffix = last_line:sub(ec + 2)

                    -- Move the opening parenthesis
                    -- onto its own line.
                    if
                        open_prefix:match("%S")
                        and open_suffix:match("^[ \t]*$")
                        and not open_prefix:find("//", 1, true)
                        and not open_prefix:find("/*", 1, true)
                        and not open_prefix:match("^%s*#")
                    then
                        edits[#edits + 1] = {
                            row = sr + 1,
                            text = open_prefix:gsub("[ \t]+$", "") .. "\n" .. indent .. "(",
                        }
                    end

                    -- Move the closing parenthesis
                    -- onto its own line.
                    if
                        close_prefix:match("%S")
                        and not close_prefix:find("//", 1, true)
                        and not close_prefix:find("/*", 1, true)
                        and not close_prefix:match("^%s*#")
                        and (close_suffix:match("^[ \t]*$") or (is_return and close_suffix:match("^;[ \t]*$")))
                    then
                        edits[#edits + 1] = {
                            row = er + 1,
                            text = close_prefix:gsub("[ \t]+$", "") .. "\n" .. indent .. ")" .. close_suffix,
                        }
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    -- Avoid conflicting edits on the same line.
    local counts = {}

    for _, edit in ipairs(edits) do
        counts[edit.row] = (counts[edit.row] or 0) + 1
    end

    table.sort(edits, function(a, b)
        return a.row > b.row
    end)

    for _, edit in ipairs(edits) do
        if counts[edit.row] == 1 then
            lines[edit.row] = edit.text
        end
    end

    return table.concat(lines, "\n")
end

-- Align logical operators in multiline conditions.
function M.format_logical_operators(source)
    -- Skip traversal when no relevant logical operators exist.
    if not source:find("&&", 1, true) and not source:find("||", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local edits = {}

    local function align_condition(node)
        local expression = node:field("value")[1]

        if not expression then
            -- Fall back to the direct named child.
            expression = node:named_child(0)
        end

        if not expression or expression:type() ~= "binary_expression" or expression:has_error() then
            return
        end

        local sr, sc, er = expression:range()

        if sr == er or sc < 3 then
            return
        end

        -- The first operand must begin its own line.
        if not lines[sr + 1]:sub(1, sc):match("^ *$") then
            return
        end

        local function collect(binary)
            if binary:type() ~= "binary_expression" then
                return
            end

            local operator = binary:field("operator")[1]
            local left = binary:field("left")[1]
            local right = binary:field("right")[1]

            if not operator or not left or not right then
                return
            end

            local op = operator:type()

            if op ~= "&&" and op ~= "||" then
                return
            end

            local row, col = operator:range()
            local rr, rc = right:range()

            local line = lines[row + 1]
            local prefix = line:sub(1, col)

            -- Only adjust operators beginning a line,
            -- with their right operand on that line.
            if row > sr and rr == row and prefix:match("^ *$") then
                local gap = line:sub(col + #op + 1, rc)

                if gap:match("^[ \t]*$") then
                    edits[row + 1] = string.rep(" ", sc - 3) .. op .. " " .. line:sub(rc + 1)
                end
            end

            collect(left)
            collect(right)
        end

        collect(expression)
    end

    local function visit(node)
        if node:type() == "condition_clause" and not node:has_error() then
            local parent = node:parent()
            local kind = parent and parent:type()

            if kind == "if_statement" or kind == "while_statement" then
                align_condition(node)
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    for row, text in pairs(edits) do
        lines[row] = text
    end

    return table.concat(lines, "\n")
end

-- Align continuation operators in multiline
-- OpenFOAM output stream expressions.
function M.format_stream_continuations(source)
    -- Skip traversal when no stream insertion operators exist.
    if not source:find("<<", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local streams = {
        Info = true,
        Pout = true,
        Perr = true,
        Sout = true,
        Serr = true,
        ["Foam::Info"] = true,
        ["Foam::Pout"] = true,
        ["Foam::Perr"] = true,
        ["Foam::Sout"] = true,
        ["Foam::Serr"] = true,
    }

    local edits = {}

    -- Collect the left-associative chain of
    -- stream insertion operators.
    local function collect_chain(node, operators)
        if not node then
            return nil
        end

        if node:type() ~= "binary_expression" then
            return node
        end

        local operator = node:field("operator")[1]
        local left = node:field("left")[1]

        if not operator or operator:type() ~= "<<" or not left then
            return nil
        end

        local first = collect_chain(left, operators)

        operators[#operators + 1] = operator

        return first
    end

    local function align_stream(node)
        local operators = {}

        local first = collect_chain(node, operators)

        if not first or #operators < 2 then
            return
        end

        local name = vim.treesitter.get_node_text(first, source)

        if not streams[name] then
            return
        end

        local first_row = first:range()

        local operator_row, operator_col = operators[1]:range()

        -- Only process expressions whose first
        -- insertion operator follows the stream
        -- identifier on the same line.
        if operator_row ~= first_row then
            return
        end

        for i = 2, #operators do
            local row, col = operators[i]:range()

            if row > operator_row then
                local line = lines[row + 1]
                local prefix = line:sub(1, col)

                -- Only modify leading indentation.
                if prefix:match("^ *$") then
                    edits[row + 1] = string.rep(" ", operator_col) .. line:sub(col + 1)
                end
            end
        end
    end

    local function visit(node)
        if node:type() == "binary_expression" then
            local operator = node:field("operator")[1]

            if operator and operator:type() == "<<" then
                local parent = node:parent()
                local is_left_child = false

                if parent and parent:type() == "binary_expression" then
                    local parent_operator = parent:field("operator")[1]

                    local parent_left = parent:field("left")[1]

                    is_left_child = parent_operator
                        and parent_operator:type() == "<<"
                        and parent_left
                        and parent_left:id() == node:id()
                end

                -- Process only the outermost
                -- expression in each insertion chain.
                if not is_left_child then
                    align_stream(node)
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    for row, text in pairs(edits) do
        lines[row] = text
    end

    return table.concat(lines, "\n")
end

-- Restore indentation of multiline operands
-- in finite-volume equations.
function M.format_equation_operands(source)
    -- Skip traversal when no finite-volume operators exist.
    if not source:find("fvm::", 1, true) and not source:find("fvc::", 1, true) then
        return source
    end

    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local edits = {}

    local function align_operand(binary)
        local operator = binary:field("operator")[1]
        local right = binary:field("right")[1]

        if not operator or not right then
            return
        end

        local op = operator:type()

        if op ~= "+" and op ~= "-" then
            return
        end

        if right:type() ~= "call_expression" then
            return
        end

        local name = right:field("function")[1]
        local arguments = right:field("arguments")[1]

        if not name or not arguments then
            return
        end

        local function_name = vim.treesitter.get_node_text(name, source)

        if not function_name:match("^fvm::") and not function_name:match("^fvc::") then
            return
        end

        local opening = arguments:child(0)
        local closing = arguments:child(arguments:child_count() - 1)

        if not opening or not closing or opening:type() ~= "(" or closing:type() ~= ")" or arguments:has_error() then
            return
        end

        local op_row, op_col = operator:range()
        local nr, nc = name:range()
        local sr, sc = opening:range()
        local er, ec = closing:range()

        -- Require the operator and function name
        -- to occupy the same line.
        if nr ~= op_row then
            return
        end

        if not lines[op_row + 1]:sub(1, op_col):match("^ *$") then
            return
        end

        -- Require a separate opening parenthesis
        -- and a multiline argument list.
        if sr <= nr or er <= sr then
            return
        end

        if not lines[sr + 1]:sub(1, sc):match("^ *$") then
            return
        end

        if not lines[sr + 1]:sub(sc + 2):match("^ *$") then
            return
        end

        if not lines[er + 1]:sub(1, ec):match("^ *$") then
            return
        end

        if not lines[er + 1]:sub(ec + 2):match("^ *$") then
            return
        end

        -- Align the opening parenthesis with
        -- the beginning of the function name.
        local delta = nc - sc

        if delta == 0 then
            return
        end

        edits[#edits + 1] = {
            first = sr + 1,
            last = er + 1,
            delta = delta,
        }
    end

    -- Traverse only the additive expression tree
    -- of a finite-volume equation.
    local function collect(node)
        if node:type() ~= "binary_expression" then
            return
        end

        local operator = node:field("operator")[1]

        if not operator then
            return
        end

        local op = operator:type()

        if op ~= "+" and op ~= "-" and op ~= "==" then
            return
        end

        align_operand(node)

        local left = node:field("left")[1]
        local right = node:field("right")[1]

        if left then
            collect(left)
        end

        if right then
            collect(right)
        end
    end

    local function visit(node)
        if node:type() == "argument_list" and not node:has_error() then
            for child in node:iter_children() do
                if child:type() == "binary_expression" then
                    local text = vim.treesitter.get_node_text(child, source)

                    if text:find("fvm::", 1, true) or text:find("fvc::", 1, true) then
                        collect(child)
                    end
                end
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    local occupied = {}

    for _, edit in ipairs(edits) do
        local safe = true

        for row = edit.first, edit.last do
            local line = lines[row]

            if occupied[row] then
                safe = false
                break
            end

            if line and line:match("%S") then
                local indent = #(line:match("^ *") or "")

                if indent + edit.delta < 0 or line:match("^ *\t") or line:match("^%s*#") then
                    safe = false
                    break
                end
            end
        end

        if safe then
            for row = edit.first, edit.last do
                local line = lines[row]

                if line and line:match("%S") then
                    local indent = #(line:match("^ *") or "")

                    lines[row] = string.rep(" ", indent + edit.delta) .. line:sub(indent + 1)
                end

                occupied[row] = true
            end
        end
    end

    local output = table.concat(lines, "\n")

    -- Reject changes that alter lexical tokens.
    local valid, reason = M.verify_tokens(source, output)

    if not valid then
        return source, reason
    end

    return output
end

-- Extract preprocessor directive lines.
-- Ignore indentation but preserve directive contents.
function M.get_preprocessor_directives(source)
    local root = treesitter.get_root(source)

    local lines = vim.split(source, "\n", { plain = true })

    local directives = {}
    local seen = {}

    local keywords = {
        ["#include"] = true,
        ["#define"] = true,
        ["#if"] = true,
        ["#ifdef"] = true,
        ["#ifndef"] = true,
        ["#elif"] = true,
        ["#elifdef"] = true,
        ["#elifndef"] = true,
        ["#else"] = true,
        ["#endif"] = true,
        ["preproc_directive"] = true,
    }

    local function visit(node)
        if keywords[node:type()] then
            local row, col = node:range()

            if not seen[row] then
                local line = lines[row + 1]

                directives[#directives + 1] = {
                    row = row,
                    col = col,
                    text = line:sub(col + 1),
                }

                seen[row] = true
            end
        end

        for child in node:iter_children() do
            visit(child)
        end
    end

    visit(root)

    table.sort(directives, function(a, b)
        return a.row < b.row
    end)

    return directives
end

-- Normalize insignificant preprocessor whitespace
-- while preserving token content and adjacency.
function M.normalize_preprocessor_directive(text)
    local normalized = text:gsub("^#[ \t]+", "#")

    local keyword = normalized:match("^#([%a_]+)")

    local supported = {
        include = true,
        define = true,
        undef = true,
        ["if"] = true,
        ifdef = true,
        ifndef = true,
        elif = true,
        elifdef = true,
        elifndef = true,
        ["else"] = true,
        endif = true,
    }

    -- Preserve unrecognized and implementation-specific
    -- directives using the original normalization policy.
    if not supported[keyword] then
        return normalized
    end

    local header_start
    local header_end

    if keyword == "include" then
        header_start = normalized:find("^#include[ \t]+<")

        if header_start then
            header_start = normalized:find("<", 1, true)
            header_end = normalized:find(
                ">", header_start + 1, true
            )

            if not header_end then
                return normalized
            end
        elseif not normalized:match('^#include[ \t]+"') then
            -- Preserve macro-expanded include arguments.
            return normalized
        end
    end

    local tokens = lexer.tokenize(normalized)

    if not tokens or #tokens == 0 then
        return normalized
    end

    local parts = { tokens[1].text }

    for i = 2, #tokens do
        local previous = tokens[i - 1]
        local current = tokens[i]

        local gap = normalized:sub(
            previous.end_byte + 1,
            current.start_byte
        )

        local inside_header =
            header_start
            and previous.end_byte >= header_start
            and current.start_byte < header_end

        if inside_header then
            -- Header names are not ordinary C++ expressions.
            -- Preserve their internal whitespace exactly.
            parts[#parts + 1] = gap

        elseif
            keyword == "define"
            and (
                previous.text == "##"
                or current.text == "##"
            )
        then
            -- Whitespace around token-pasting operators
            -- does not affect token concatenation.

        elseif gap:match("^[ \t]+$") then
            -- Preserve whitespace presence, but not length.
            parts[#parts + 1] = " "

        else
            -- Preserve adjacency and unexpected characters.
            parts[#parts + 1] = gap
        end

        parts[#parts + 1] = current.text
    end

    return table.concat(parts)
end

function M.verify_preprocessor_directives(original, formatted)
    if original == formatted then
        return true
    end

    local before = M.get_preprocessor_directives(original)

    local after = M.get_preprocessor_directives(formatted)

    if #before ~= #after then
        return false,
            string.format(
                "Preprocessor directive count differs" .. "\n  Original:  %d" .. "\n  Formatted: %d",
                #before,
                #after
            )
    end

    for i = 1, #before do
        if M.normalize_preprocessor_directive(before[i].text) ~= M.normalize_preprocessor_directive(after[i].text) then
            return false,
                string.format(
                    "Preprocessor directive %d differs"
                        .. "\n  Original:  line %d"
                        .. "\n    %s"
                        .. "\n  Formatted: line %d"
                        .. "\n    %s",
                    i,
                    before[i].row + 1,
                    before[i].text,
                    after[i].row + 1,
                    after[i].text
                )
        end
    end

    return true
end

return M
