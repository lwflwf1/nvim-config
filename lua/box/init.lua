-- box: the personal module. Everything custom lives here -- workflow tooling,
-- plugin patches and small enhancements -- in the mini/snacks style (one
-- submodule per concern). Loaded in two phases from init.lua:
--
--   require("box").setup()       -- early: keymaps / autocmds / commands
--   require("box").setup_late()  -- after lazy: needs plugin rtp / loaded state
--
-- Submodules (lua/box/):
--   project          root detection + auto-cwd + root picker (<leader>p*)
--   sos              SOS source control + generator commands (<leader>s*)
--   sessions         mini.sessions name/save/pick helpers (keymaps + lualine)
--   terminals        picker over live snacks terminals (<leader>fe / :Terminals)
--   toggle_value     SystemVerilog value toggling (<leader>sw)
--   trim             trim trailing whitespace / CRs (<leader>ue)
--   path             <C-g> = file info + copy path (also lualine filename)
--   colemak          Colemak-DH: keep hjkl on H/J/K/L physical keys (<leader>uk,
--                    off by default = plain qwerty)
--   wins             window move/resize (<M-hjkl>, arrows)
--   multicursor      nvim 0.13 multicursor glue (<C-j/k/n/p>, <Esc>)
--   smart_gf         file:line-aware gf/gF
--   winpick          press-a-letter window picker (terminal gf flow)
--   lsp              LSP server config + pick_config
--   parsers          treesitter parser list (data)
--   theme            colorscheme persistence + <leader>uC + lualine theme
--   hl               highlight groups the colorschemes don't define (re-applied
--                    on ColorScheme -- a colorscheme's `hi clear` wipes them)
--   picker_hl        picker-window float-bg patch (called from plugins/snacks.lua)
--   tools            :ToolInstall / :ToolUpdate
--   neovide          GUI settings (called from ginit.vim)
--   battery          lualine battery helper
--   fff_picker       fff-backed snacks picker sources (patch)
--   notifier_anim    snacks notifier enter/exit animation (patch)
--   tabout           TabOut-rules rule engine for the smart multistep
--                    Tab/S-Tab (chains declared in plugins/editing.lua)
--   sticky           WIP
local M = {}

function M.setup()
    require("box.hl").setup()
    require("box.colemak").setup()
    require("box.multicursor").setup()
    require("box.smart_gf").setup()
    require("box.wins").setup()
    require("box.trim").setup()
    require("box.toggle_value").setup()
    require("box.terminals").setup()
    require("box.project").setup()
    require("box.sos").setup()
    require("box.path").setup()
    require("box.sticky").setup(
        {
            single_key_mode = true,
            mappings = {
                g = {
                    keys = { "t", },
                },
                ["]"] = {
                    keys = { "h", "o", "b", "y", "d", "v", },
                },
                ["["] = {
                    keys = { "h", "o", "b", "y", "d", "v", },
                },
            }
        }
    )

    local ts_diagnostics_ft = { "systemverilog" }

    vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("box.ts_diagnostics_lazy", { clear = true }),
        pattern = ts_diagnostics_ft,
        once = true,
        callback = function ()
            require("box.ts_diagnostics").setup({
                enabled_ft = ts_diagnostics_ft,
            })
        end,
    })

end

function M.setup_late()
    require("box.theme").setup()
    require("box.lsp").setup()
    require("box.tools")
end

return M
