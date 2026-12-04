return {
    {
        "echasnovski/mini.nvim",
        event = "VeryLazy",
        config = function()
            require("mini.pairs").setup()
            vim.api.nvim_create_autocmd("FileType", {
                pattern = { "TelescopePrompt", "vim" },
                callback = function() vim.b.minipairs_disable = true end,
            })
            vim.api.nvim_create_autocmd("FileType", {
                pattern = "rust",
                callback = function()
                    vim.keymap.set("i", "'", "'", { buffer = true })
                    require("mini.pairs").map_buf(0, "i", "<", {
                        action = "open",
                        pair = "<>",
                        neigh_pattern = "^[%a%d:_]",
                    })
                    require("mini.pairs").map_buf(0, "i", ">", {
                        action = "close",
                        pair = "<>",
                        neigh_pattern = "^[%a%d:_]",
                    })
                end,
            })
            vim.api.nvim_create_autocmd("FileType", {
                pattern = "systemverilog",
                callback = function()
                    vim.keymap.set("i", "'", "'", { buffer = true })
                    vim.keymap.set("i", "`", "`", { buffer = true })
                end,
            })

            require("mini.surround").setup({
                n_lines = 10,
                mappings = {
                    add         = "sy",
                    delete      = "sd",
                    replace     = "sr",
                    find        = "",
                    find_left   = "",
                    highlight   = "",
                    suffix_last = "",
                    suffix_next = "",
                },
                search_method = "cover_or_next",
            })
            -- vim.keymap.set("x", "S", [[:<C-u>lua MiniSurround.add("visual")<CR>]], { silent = true })


            require("mini.align").setup()

            require("mini.operators").setup({
                evaluate = { prefix = "g=" },
                exchange = { prefix = "" },
                multiply = { prefix = "" },
                replace  = { prefix = "s" },
                sort     = { prefix = "" },
            })
            require("box.mc_replace").setup()

            require("mini.bracketed").setup({
                file = { suffix = '' },
                comment = { suffix = '' },
                location = { suffix = '' },
                buffer = { suffix = '' },
            })

            -- Exclusive word highlight: Snacks.words (LSP documentHighlight) vs
            -- mini.cursorword (lexical). Disable mini per-buffer when an LSP
            -- client supports documentHighlight; no LSP -> mini stays on.
            require("mini.cursorword").setup({})
            local hl_method = "textDocument/documentHighlight"
            local function has_lsp_highlight(buf)
                return #vim.lsp.get_clients({ bufnr = buf, method = hl_method }) > 0
            end
            vim.api.nvim_create_autocmd("LspAttach", { callback = function(args)
                local client = vim.lsp.get_client_by_id(args.data.client_id)
                if client and client:supports_method(hl_method, args.buf) then
                    vim.b[args.buf].minicursorword_disable = true
                end
            end })
            vim.api.nvim_create_autocmd("LspDetach", { callback = function(args)
                vim.schedule(function()
                    if vim.api.nvim_buf_is_valid(args.buf) then
                        vim.b[args.buf].minicursorword_disable = has_lsp_highlight(args.buf)
                    end
                end)
            end })

            local keymap = require("mini.keymap")
            keymap.map_combo("i", "jj", "<BS><BS><C-\\><C-n>", { delay = 500 })
            keymap.map_combo("t", "jj", "<BS><BS><C-\\><C-n>", { delay = 500 })

            keymap.map_multistep("n", "]]", {
                {
                    condition = function()
                        local ok, w = pcall(require, "snacks.words")
                        if not (ok and w.is_enabled({ modes = true })) then return false end
                        local refs, idx = w.get()
                        return idx ~= nil and refs[idx + vim.v.count1] ~= nil
                    end,
                    action = function()
                        local n = vim.v.count1
                        return function() require("snacks.words").jump(n) end
                    end,
                },
                {
                    condition = function() return vim.fn.expand("<cword>") ~= "" end,
                    action = function()
                        local n, word = vim.v.count1, vim.fn.expand("<cword>")
                        return function()
                            local pat = "\\V\\<" .. vim.fn.escape(word, "\\") .. "\\>"
                            for _ = 1, n do
                                if vim.fn.search(pat, "W") == 0 then break end
                            end
                        end
                    end,
                },
            })
            keymap.map_multistep("n", "[[", {
                {
                    condition = function()
                        local ok, w = pcall(require, "snacks.words")
                        if not (ok and w.is_enabled({ modes = true })) then return false end
                        local refs, idx = w.get()
                        return idx ~= nil and refs[idx - vim.v.count1] ~= nil
                    end,
                    action = function()
                        local n = -vim.v.count1
                        return function() require("snacks.words").jump(n) end
                    end,
                },
                {
                    condition = function() return vim.fn.expand("<cword>") ~= "" end,
                    action = function()
                        local n, word = vim.v.count1, vim.fn.expand("<cword>")
                        return function()
                            local pat = "\\V\\<" .. vim.fn.escape(word, "\\") .. "\\>"
                            for _ = 1, n do
                                if vim.fn.search(pat, "Wb") == 0 then break end
                            end
                        end
                    end,
                },
            })

            -- Smart multistep keys: the rule engine lives in box/tabout.lua
            -- (imports nothing), the chains are declared HERE against mini.
            -- Priority: cursortab prediction > blink menu > tab-out > raw keys.
            local tabout = require("box.tabout")
            local pair_space = require("box.pair_space")
            -- same condition mini.keymap's `blink_accept` builtin uses
            local mc = require("box.multicursor")

            -- cursortab steps, shared by the <Tab>, <S-Tab> and <Esc> chains.
            -- State comes from the `init` hook in plugins/cursortab.lua, which
            -- records the WHOLE CursortabStateChanged payload in
            -- vim.g.cursortab_status. cursortab exposes no is_visible(), and a
            -- step table without a callable `condition` is rejected outright by
            -- mini.keymap (keymap.lua:657). The tracked state is the CONDITION
            -- only -- it is written from a vim.schedule'd RPC callback, so it
            -- can lag a tick behind reality; accept()'s own return value is
            -- what actually decides whether the chain continues.
            local VISIBLE_STATES = { "HasCompletion", "HasCursorTarget", "StreamingCompletion" }
            local function prediction_visible()
                local st = vim.g.cursortab_status
                if type(st) ~= "table" then return false end
                -- `.state` is the documented field, but do not depend on it
                -- alone: a Go RPC table is not a contract we control, and
                -- trusting one key is what made this report "Idle" forever.
                if vim.tbl_contains(VISIBLE_STATES, st.state) then return true end
                for _, v in pairs(st) do
                    if vim.tbl_contains(VISIBLE_STATES, v) then return true end
                end
                return false
            end
            local function prediction_accept()
                local ok, accepted = pcall(function()
                    return require("cursortab").accept()
                end)
                -- `false` -> mini.keymap keeps asking the following steps;
                -- `""` -> consume the key (accept() already applied the edit)
                return (ok and accepted) and "" or false
            end
            -- No public dismiss(); on_reject() is the daemon's RPC callback for
            -- exactly this (clear the awaiting flag + close all overlays), so
            -- calling it is what the daemon itself would do on a rejection.
            local function prediction_dismiss()
                pcall(function()
                    require("cursortab").on_reject()
                end)
            end

            -- smart <Tab> (normal): accept/jump a cursortab prediction > raw
            -- <Tab> (= <C-i>, jumplist forward). This is where the Cursor
            -- rhythm lives -- jump once, accept once, jump again -- and normal
            -- mode is the only place it makes sense; the insert chain below
            -- handles inline ghost text. Step actions must be FUNCTIONS: a bare
            -- `require("cursortab").accept()` would be called while this table
            -- is built (i.e. at startup), and the plugin is absent on RHEL6.
            keymap.map_multistep("n", "<Tab>", {
                { condition = prediction_visible, action = prediction_accept },
                "luasnip_next",
            })

            -- smart <Tab> (insert): cursortab ghost text > blink next > TabOut >
            -- raw.
            keymap.map_multistep("i", "<Tab>", {
                -- accept the AI suggestion first (it beats motion)
                { condition = prediction_visible, action = prediction_accept },
                "blink_next",
                "luasnip_next",
                { condition = tabout.condition, action = tabout.action },
            })
            keymap.map_multistep("s", "<Tab>", { "blink_next", "luasnip_next" })
            keymap.map_multistep("i", "<S-Tab>", {
                "blink_prev",
                "luasnip_prev",
                -- step back in over a closer (beyond TabOut; no S-Tab there)
                { condition = tabout.back_in_condition, action = function() return "<Left>" end },
                -- VSCode muscle memory: S-Tab in the indent zone dedents (mini
                -- builtin maps it to <C-d> / << per mode); raw S-Tab has no
                -- native behavior
                "decrease_indent",
            })
            -- space inside empty pairs: (|) -> ( | )
            keymap.map_multistep("i", "<Space>", {
                { condition = pair_space.space_condition, action = pair_space.space_action },
            })
            -- CR: blink accept (selected item only) > mini.pairs pair expansion
            -- > raw CR. Replaces blink's own `accept+fallback` CR entry, whose
            -- fallback forwarding to minipairs' expr map is the fragile part.
            keymap.map_multistep("i", "<CR>", { "blink_accept", "minipairs_cr" })

            -- CR in cmdline/search is ONE press: accept the selected completion
            -- AND run the line. `blink_accept` needs a second <CR> because a
            -- mini.keymap step only feeds keys after the mapping (its action is
            -- `<Cmd>lua require("blink.cmp").accept()<CR>`), which merely fills
            -- the cmdline; `accept_and_enter` instead feeds the <CR> from the
            -- accept callback, so the updated line runs immediately (accept
            -- itself is vim.schedule'd, so the ordering is safe).
            -- The condition is deliberately the same as `blink_accept` (menu
            -- visible + item selected): a plain CR must stay "run what I typed",
            -- never "run item 1 instead" — that would rewrite `:e foo.lua` into
            -- some other match. `accept_and_enter`, not
            -- `select_accept_and_enter`: with no selection `list.accept()`
            -- returns early and the press would be swallowed.
            keymap.map_multistep("c", "<CR>", {
                {
                    condition = function ()
                        local ok, blink = pcall(require, "blink.cmp")
                        return ok and blink.is_menu_visible() and blink.get_selected_item() ~= nil
                    end,
                    action = function()
                        return "<Cmd>lua require('blink.cmp').accept_and_enter()<CR>"
                    end,
                },
                "minipairs_cr",
            })

            local function snippet_jumpable()
                local ok, ls = pcall(require, "luasnip")
                return ok and ls.expand_or_locally_jumpable()
            end
            local function snippet_clear_jump()
                local ls = require("luasnip")
                vim.schedule(function()
                    local mode = vim.api.nvim_get_mode().mode
                    if mode == "s" or mode == "S" or mode == "\19" then
                        local node = ls.session.current_nodes[vim.api.nvim_get_current_buf()]
                        if node and node.type == require("luasnip.util.types").insertNode then
                            node:set_text({ "" })
                        end
                    end
                    ls.expand_or_jump()
                end)
                return ""
            end
            keymap.map_multistep({ "i", "s" }, "<C-j>", { { condition = snippet_jumpable, action = snippet_clear_jump } })

            keymap.map_multistep({ "n", "x", "i" }, "<Esc>", {
                {
                    condition = function ()
                        local ok, blink = pcall(require, "blink.cmp")
                        return ok and blink.is_menu_visible()
                    end,
                    action = function()
                        require("blink.cmp").cancel()
                    end,
                },
                { condition = prediction_visible, action = prediction_dismiss },
                {
                    condition = function ()
                        local ok, ls = pcall(require, "luasnip")
                        return ok and ls.in_snippet()
                    end,
                    action = function ()
                        require("luasnip").unlink_current()
                    end
                },
                { condition = mc.is_active, action = mc.clear },
                { condition = function() return vim.v.hlsearch == 1 end,
                  action = function() vim.cmd("nohlsearch") end },
            })

            -- smart <BS>: collapse ( | ) back to (|), else mini.pairs pair
            -- deletion / classic BS. minipairs_bs always returns keys (never
            -- false), so it must stay last.
            keymap.map_multistep("i", "<BS>", {
                { condition = pair_space.bs_condition, action = pair_space.bs_action },
                "minipairs_bs",
            })

            require("mini.move").setup({
                mappings = {
                    left  = "<M-H>", right = "<M-L>",
                    down  = "<M-J>", up    = "<M-K>",
                    line_left  = "<M-H>", line_right = "<M-L>",
                    line_down  = "<M-J>", line_up    = "<M-K>",
                },
            })

            require("mini.trailspace").setup()

            -- split-resize animation only: snacks.scroll already animates
            -- scrolling (mini's would double up), open/close animate *all*
            -- windows by default (floats included, fighting the picker/notifier
            -- animations), and the cursor animation draws a buffer-wide extmark
            -- (with the same buffer in two windows the flying mark shows in
            -- both -- "two cursors"). RHEL6 skips animations repo-wide.
            require("mini.animate").setup({
                cursor = { enable = false },
                scroll = { enable = false },
                resize = {
                    enable = not vim.g.is_rhel6,
                    timing = require("mini.animate").gen_timing.cubic({ duration = 150, unit = "total" }),
                },
                open = { enable = false },
                close = { enable = false },
            })

            -- named sessions, manual-first: <leader>ps prompts for a name on
            -- the first save, then writes back silently (v:this_session is set
            -- by both read and write); autowrite keeps that one session
            -- updated on exit -- it never creates sessions for other dirs
            require("mini.sessions").setup({ autowrite = true })

            local sessions = require("mini.sessions")
            vim.keymap.set("n", "<leader>ps", function() require("box.sessions").save() end,
                { desc = "Save Session" })
            vim.keymap.set("n", "<leader>pl", function()
                sessions.write(sessions.config.file)
            end, { desc = "Save Local Session" })
            vim.keymap.set("n", "<leader>pr", function()
                local latest = sessions.get_latest()
                if latest then
                    sessions.read(latest)
                else
                    vim.notify("No session available", vim.log.levels.INFO)
                end
            end, { desc = "Restore Latest Session" })
            vim.keymap.set("n", "<leader>pc", function() require("box.sessions").pick_read() end,
                { desc = "Select Session" })
            vim.keymap.set("n", "<leader>pd", function()
                -- force: allow deleting the currently loaded session (mini clears
                -- v:this_session, so autowrite won't recreate it on exit)
                sessions.select("delete", { force = true })
            end, { desc = "Delete Session" })
        end,
    },
    {
        "folke/ts-comments.nvim",
        event = { "BufReadPre", "BufNewFile" },
        opts = {
            lang = {
                tc = "# %s",
                ralf = "# %s",
            },
        },
    },
    {
        "folke/flash.nvim",
        event = "VeryLazy",
        opts = {
            modes = {
                char = {
                    jump_labels = true,
                },
            },
        },
        keys = {
            { "M", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash" },
            -- { "<M-K>", mode = { "n" }, function()
            --     require("flash").jump({
            --         action = function(match)
            --             local bufnr = vim.api.nvim_win_get_buf(match.win)
            --             local line = vim.api.nvim_buf_get_lines(bufnr, match.pos[1] - 1, match.pos[1], false)[1] or ""
            --             vim.lsp.buf_request(bufnr, "textDocument/hover", function(client)
            --                 local p = vim.lsp.util.make_position_params(match.win, client.offset_encoding)
            --                 p.position = {
            --                     line = match.pos[1] - 1,
            --                     character = vim.str_utfindex(line, client.offset_encoding, match.pos[2]),
            --                 }
            --                 return p
            --             end, require("noice.lsp.hover").on_hover)
            --         end,
            --     })
            -- end, desc = "Flash hover" },
            { "S", function() require("flash").treesitter() end, desc = "Flash Treesitter", mode = { "n" } },
            { "s", function() require("flash").treesitter() end, desc = "Flash Treesitter", mode = { "o" } },
            { "R", function() require("flash").treesitter_search() end, desc = "Flash Remote Treesitter", mode = { "o", "x" } },
            { "r", function() require("flash").remote() end, desc = "Flash Remote", mode = "o" },
            { "<c-s>", function() require("flash").toggle() end, desc = "Toggle Flash Search", mode = "c" },
        },
    },
}
