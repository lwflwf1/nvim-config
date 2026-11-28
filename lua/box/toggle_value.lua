-- SystemVerilog value toggling (<leader>sw): cycles the word under the cursor
-- through the group it belongs to in `toggle_dict`.
local M = {}

local toggle_dict = {
    { "&", "|" },
    { "~", "!" },
    { "&&", "||" },
    { "always_ff", "always_latch", "always_comb" },
    { "posedge", "negedge" },
    { "logic", "bit" },
    { "int", "bit[31:0]" },
    { "@", "wait" },
    { "<", "=" , ">"},
    { "input", "output", "ref", "inout" },
    { "'b", "'h", "'d", "'o" },
    { "endfunction", "endtask" },
    { "function", "task" },
    { "WRITE", "READ" },
    { "true", "false" },
    { "True", "False" },
    { "TRUE", "FALSE" },
}

local function is_word_char(c)
    return c ~= "" and c:match("[%w_]") ~= nil
end

local function toggle_value(direction)
    local line = vim.api.nvim_get_current_line()
    local pos = vim.api.nvim_win_get_cursor(0)
    local row, col = pos[1], pos[2] + 1

    local best
    for _, group in ipairs(toggle_dict) do
        for i, v in ipairs(group) do
            local init = 1
            while true do
                local s, e = line:find(v, init, true)
                if not s then break end
                local before = s > 1 and line:sub(s - 1, s - 1) or ""
                local after = line:sub(e + 1, e + 1)
                local bounded = (not is_word_char(v:sub(1, 1)) or not is_word_char(before))
                    and (not is_word_char(v:sub(-1)) or not is_word_char(after)
                        or v:sub(1, 1) == "'")
                if col >= s and col <= e and bounded and (not best or #v >= best.len) then
                    best = { group = group, i = i, len = #v, s = s, e = e }
                    -- only choose the first match of v
                    break;
                end
                init = s + 1
            end
        end
    end

    if not best then return end

    local group = best.group
    local i = best.i
    local next
    if direction == "next" then
        next = group[i % #group + 1]
    elseif direction == "prev" then
        next = group[(i + #group - 2) % #group + 1]
    else
        return
    end

    vim.api.nvim_buf_set_text(0, row - 1, best.s - 1, row - 1, best.e, { next })
end

function M.setup()
    vim.keymap.set("n", "[v", function ()
        toggle_value("prev")
    end, { noremap = true, silent = true, desc = "Toggle previous value" })
    vim.keymap.set("n", "]v", function ()
        toggle_value("next")
    end, { noremap = true, silent = true, desc = "Toggle next value" })
end

return M
