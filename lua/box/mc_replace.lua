-- mini.operators caches vim.v.register when the replace mapping starts, then
-- runs the operatorfunc once per cursor. With 'clipboard=unnamedplus'
-- (core/options.lua) that register is '+' after any yank, and '+' is the global
-- system clipboard, not the cursor-local register: every cursor then reads the
-- same (last) yank. Swap it for '"' in a multicursor session, using mini's own
-- H.has_extra_cursors() (already used by exchange's cascade).
--
-- Wrapping MiniOperators.replace leaves the module's mappings (`s`, `ss`,
-- counts, explicit `"a`) untouched; only the cached register is adjusted.
--
-- It also arms yanky's ring cycle after a normal-mode replace: replace is
-- dot-repeatable, so yanky's `u.` cycle works exactly like after a put.
local M = {}

local function get_H(fn)
    for i = 1, 30 do
        local name, value = debug.getupvalue(fn, i)
        if name == nil then return nil end
        if name == "H" then return value end
    end
end

-- The replace operator is dot-repeatable, so yanky's ring cycle (`u.`) works
-- after a replace exactly like after a put. Register a ring state pointing at
-- the register the replace used, and let yanky's own cycle take over from
-- there (it temporarily swaps that register before replaying the change).
local function cycle_register(register)
    return type(register) == "string" and register:find('^[0-9a-z"%-*+]$') ~= nil
end

local function loaded_yanky()
    local yanky = package.loaded["yanky"]
    if yanky == nil or yanky.config == nil then return nil end
    return yanky
end

local function clear_cycle()
    local yanky = loaded_yanky()
    if yanky then yanky.clear_ring() end
end

local function register_cycle(register)
    if not cycle_register(register) then return end
    local yanky = loaded_yanky()
    if yanky == nil then return end

    yanky.ring.state = {
        type = "p",
        register = register,
        count = 1,
        is_visual = false,
        use_repeat = true,
    }
    yanky.ring.is_cycling = false
    pcall(yanky.attach_cancel)
end

function M.setup()
    local mini = require("mini.operators")
    if mini.replace == M._wrapped then return end

    local orig = mini.replace
    if type(orig) ~= "function" then return end
    local H = get_H(orig)
    if H == nil or type(H.has_extra_cursors) ~= "function" then return end

    M._wrapped = function(mode)
        local register = mode == "visual" and vim.v.register
            or (H.cache.replace and H.cache.replace.register)
        local before = vim.api.nvim_buf_get_changedtick(0)
        local res = orig(mode)

        if mode == nil then
            -- Do not clear here: a canceled replace leaves the previous change
            -- (and its cycle) as the last change. Only multicursor needs the
            -- guard, because a stale cycle would otherwise replay on a single
            -- cursor.
            if res ~= "" and H.has_extra_cursors() then
                clear_cycle()
                local cache = H.cache and H.cache.replace
                if cache and (cache.register == "+" or cache.register == "*") then
                    cache.register = '"'
                end
            end
        else
            local changed = vim.api.nvim_buf_get_changedtick(0) > before
            -- A failed replace did not become the last change: in single
            -- cursor the previous cycle stays; mc already cleared it in the
            -- first phase. Clear only when this operator really changed
            -- something.
            if changed then
                clear_cycle()
                -- Yanky's `u.` replay only repeats a normal-mode change at the
                -- current cursor. A visual replace is not dot-repeatable at all,
                -- and in multicursor `.` would only re-run the last cursor, so
                -- arming the ring there would corrupt the other cursors.
                if mode ~= "visual" and not H.has_extra_cursors() then
                    register_cycle(register)
                end
            end
        end

        return res
    end

    mini.replace = M._wrapped
end

return M
