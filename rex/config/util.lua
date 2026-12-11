-- Helpers for blocks and the active window's layout tree, shared by the other modules.
local M = {}

M.TERMINAL = "com.superlogical.terminal"
M.LETTER = { left = "h", down = "j", up = "k", right = "l" }

---Raises the error of a Rex call that returns (result, err).
function M.check(_, err)
    if err then error(err) end
end

---@return table? the foreground process of a terminal block: name, cwd, pid, ...
function M.foreground(block_id)
    local p = rex.block.call(M.TERMINAL, "process", { block_id = block_id })
    return type(p) == "table" and p.foreground or nil
end

---Block ids under a layout node, in layout order.
function M.blocks(node, out)
    out = out or {}
    if node.block_id then table.insert(out, node.block_id) end
    if node.split then
        M.blocks(node.split.before, out)
        M.blocks(node.split.after, out)
    end
    return out
end

---@return string[] the blocks of the window's tiled layout, without floating ones
function M.tiled_blocks(win)
    local ids = {}
    for _, layer in ipairs(win.layers or {}) do
        if layer.kind == "tiled" and layer.layout then M.blocks(layer.layout, ids) end
    end
    return ids
end

---@return table? window, table? path the active window, and the splits from its tiled
---layout's root to its focused block (nil when the focused block floats)
function M.focused_place()
    local view = rex.session.view({})
    if not view then return nil end
    for _, win in ipairs(view.windows or {}) do
        if win.window_id == view.active_window_id then
            local id = win.focused_block_id
            for _, layer in ipairs(win.layers or {}) do
                if layer.kind == "tiled" and layer.layout then
                    local path = {}
                    local function walk(node)
                        if node.block_id == id then return true end
                        if not node.split then return false end
                        for _, side in ipairs({ "before", "after" }) do
                            table.insert(path, { node = node, side = side })
                            if walk(node.split[side]) then return true end
                            table.remove(path)
                        end
                        return false
                    end
                    if walk(layer.layout) then return win, path end
                end
            end
            return win, nil
        end
    end
    return nil
end

---The block at a node's `side` ("before" or "after") end.
function M.leaf(node, side)
    while node.split do node = node.split[side] end
    return node.block_id
end

---@return boolean the focused block's rect touches the window's edge on that side
function M.at_layout_edge(path, dir)
    local rect = path[#path] and path[#path].node.split[path[#path].side].rect or { 0, 0, 1, 1 }
    local x, y, w, h = rect[1], rect[2], rect[3], rect[4]
    local eps = 1e-6
    if dir == "left" then return x <= eps end
    if dir == "right" then return x + w >= 1 - eps end
    if dir == "up" then return y <= eps end
    return y + h >= 1 - eps
end

return M
