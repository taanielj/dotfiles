-- cmd+hjkl moves focus and alt+hjkl resizes across Neovim windows, Rex panes and macOS
-- windows, as in the Herdr app:
-- - With nvim in front, the key goes to nvim (nvim/lua/lib/splits.lua). At its edge nvim
--   calls nav_outside or resize_outside here through `rex do`.
-- - Otherwise the key moves focus to, or resizes toward, the Rex pane that way.
-- - At the layout's edge of an unzoomed pane, Hammerspoon focuses or resizes the macOS
--   window (hammerspoon/init.lua, which leaves these keys to Rex while Rex is in front).
local util = require("config.util")
local hammerspoon = require("config.hammerspoon")

local STEP, FINE_STEP = 0.03, 0.01 -- fraction of the window per resize press

---@return boolean the name is Neovim's or Vim's, as herdr-splits matches it
local function is_vim(name)
    name = name:lower():gsub("diff$", ""):gsub("^g", "")
    return name == "view" or name:match("^l?n?vim?x?$") ~= nil
end

local function runs_vim(block_id)
    local fg = util.foreground(block_id)
    return fg ~= nil and is_vim(fg.name or "")
end

local function nav_outside(dir)
    local win, path = util.focused_place()
    if win and path and not win.tiled_zoomed_block_id and util.at_layout_edge(path, dir)
        and hammerspoon(("focusWindow('%s')"):format(dir)) then
        return
    end
    -- Like herdr-splits: unzoom first, and wrap around at the edge
    if win and win.tiled_zoomed_block_id then rex.session.zoom_block({ zoom = false }) end
    rex.session.focus_direction({ direction = dir, wrap = true })
end

local function resize_outside(dir, fine)
    local step = fine and FINE_STEP or STEP
    local win, path = util.focused_place()
    if not win or not path or win.tiled_zoomed_block_id then return end
    local axis = (dir == "left" or dir == "right") and "horizontal" or "vertical"
    -- The innermost split on the key's axis holds the border to move
    for i = #path, 1, -1 do
        local split = path[i].node.split
        if split.direction == axis then
            local size = axis == "horizontal" and path[i].node.rect[3] or path[i].node.rect[4]
            local delta = (dir == "right" or dir == "down") and step / size or -step / size
            rex.session.resize_pane({
                direction = axis,
                before_block_id = util.leaf(split.before, "after"),
                after_block_id = util.leaf(split.after, "before"),
                ratio = math.min(0.95, math.max(0.05, split.ratio + delta)),
            })
            return
        end
    end
    -- No split on that axis: the pane spans the window. Resize the macOS window instead.
    hammerspoon(("resizeWindow('%s', %s)"):format(dir, fine and FINE_STEP or "nil"))
end

rex.action({
    name = "nav",
    title = "Navigate (nvim, panes, macOS windows)",
    args = { direction = "string" },
    run = function(ctx, args)
        if runs_vim(ctx.block_id) then
            rex.client.queue("pane.send_key", { key = "ctrl+" .. util.LETTER[args.direction] })
        else
            nav_outside(args.direction)
        end
    end,
})

rex.action({
    name = "nav_outside",
    title = "Navigate Outside nvim",
    description = "Called by nvim at its edge (nvim/lua/lib/splits.lua).",
    args = { direction = "string" },
    run = function(_, args) nav_outside(args.direction) end,
})

rex.action({
    name = "nav_window",
    title = "Focus macOS Window",
    args = { direction = "string" },
    run = function(_, args) hammerspoon(("focusWindow('%s')"):format(args.direction)) end,
})

rex.action({
    name = "resize",
    title = "Resize (nvim, panes, macOS windows)",
    args = { direction = "string", fine = "boolean?" },
    repeats = true,
    run = function(ctx, args)
        if runs_vim(ctx.block_id) then
            local mods = args.fine and "alt+shift+" or "alt+"
            rex.client.queue("pane.send_key", { key = mods .. util.LETTER[args.direction] })
        else
            resize_outside(args.direction, args.fine)
        end
    end,
})

rex.action({
    name = "resize_outside",
    title = "Resize Outside nvim",
    description = "Called by nvim at its edge (nvim/lua/lib/splits.lua).",
    args = { direction = "string", fine = "boolean?" },
    run = function(_, args) resize_outside(args.direction, args.fine) end,
})
