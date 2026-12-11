-- Closing panes and arranging the active tab's layout, as the Herdr app does.
local util = require("config.util")
local check = util.check

-- Rex's pane.close leaves a tab's last pane open; the Herdr app closes the tab with it
rex.action({
    name = "close_pane",
    title = "Close Pane (or Tab with Its Last Pane)",
    run = function()
        local win = util.focused_place()
        local blocks = {}
        for _, layer in ipairs(win and win.layers or {}) do
            if layer.layout then util.blocks(layer.layout, blocks) end
        end
        rex.client.queue(#blocks == 1 and "client.tab.close" or "pane.close", {})
    end,
})

-- prefix+space cycles the active tab through tmux's layouts, as the Herdr app's
-- keys.layout-next does (herdr/app/mods/keys/layouts.js). Every pane but the first
-- floats out of the layout, then goes back in the next layout's place. The programs
-- keep running. The cycle position is kept per tab until the config reloads.
local LAYOUTS = { "even-horizontal", "even-vertical", "main-vertical", "main-horizontal", "tiled" }
local layout_of = {}

local function slice(t, i, j)
    local out = {}
    for k = i, j or #t do out[#out + 1] = t[k] end
    return out
end

-- Places ids[2..] after ids[1] in a line, splitting ids[1]'s space evenly
local function line(ids, direction)
    for i = 2, #ids do
        check(rex.session.move_block({
            block_id = ids[i], anchor_block_id = ids[i - 1], direction = direction,
            side = "after", ratio = 1 / (#ids - i + 2),
        }))
    end
end

local function arrange(layout, ids)
    local rest = slice(ids, 2)
    if layout == "even-horizontal" then
        line(ids, "horizontal")
    elseif layout == "even-vertical" then
        line(ids, "vertical")
    elseif layout == "main-vertical" or layout == "main-horizontal" then
        local main, side = "horizontal", "vertical"
        if layout == "main-horizontal" then main, side = "vertical", "horizontal" end
        line({ ids[1], rest[1] }, main)
        line(rest, side)
    else -- tiled
        local cols = math.ceil(math.sqrt(#ids))
        local rows, starts = {}, {}
        for i = 1, #ids, cols do
            rows[#rows + 1] = slice(ids, i, math.min(i + cols - 1, #ids))
            starts[#starts + 1] = ids[i]
        end
        line(starts, "vertical")
        for _, row in ipairs(rows) do line(row, "horizontal") end
    end
end

-- After a failed step, puts every pane still floating back beside the first one
local function rescue(ids)
    local win = util.focused_place()
    local placed = {}
    for _, id in ipairs(win and util.tiled_blocks(win) or {}) do placed[id] = true end
    for _, id in ipairs(ids) do
        if not placed[id] then rex.session.move_block({ block_id = id, anchor_block_id = ids[1] }) end
    end
end

rex.action({
    name = "layout_next",
    title = "Next Layout",
    run = function()
        local win = util.focused_place()
        if not win then return end
        local ids = util.tiled_blocks(win)
        if #ids < 2 then return end
        local index = (layout_of[win.window_id] or 0) % #LAYOUTS + 1

        if win.tiled_zoomed_block_id then check(rex.session.zoom_block({ zoom = false })) end
        local ok, err = pcall(function()
            -- float_block needs a place; each layer lasts until move_block takes its block back
            for i = 2, #ids do
                check(rex.session.float_block({ block_id = ids[i], bounds = { 0.25, 0.25, 0.5, 0.5 } }))
            end
            arrange(LAYOUTS[index], ids)
        end)
        if not ok then
            rescue(ids)
            error(err)
        end
        layout_of[win.window_id] = index
        if win.focused_block_id then check(rex.session.focus_block({ block_id = win.focused_block_id })) end
    end,
})
