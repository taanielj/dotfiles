-- Calls into Rex, whose terminals set REX_BLOCK. Where lib/herdr.lua takes a
-- pane id, these functions take a block id. The actions `run` calls live in
-- ~/.config/rex/config/.
local M = {}

M.PANE_ID_VAR = "REX_BLOCK"

-- A herdr TUI or Herdr app terminal running inside Rex handles the keys itself
function M.inside()
    return (vim.env.REX_BLOCK or "") ~= ""
        and not require("lib.herdr").inside()
        and not require("lib.herdr_app").inside()
end

---@return string?
function M.pane_id()
    local id = vim.env.REX_BLOCK
    return id ~= "" and id or nil
end

---@param cmd string[]
---@param on_success? fun()
local function system(cmd, on_success)
    vim.system(cmd, { text = true }, function(res)
        if res.code ~= 0 then
            vim.schedule(function() vim.notify("rex: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR) end)
        elseif on_success then
            vim.schedule(on_success)
        end
    end)
end

---@param cmd string[]
---@return table? the JSON it printed, nil when it failed
local function json(cmd)
    local res = vim.system(cmd, { text = true }):wait()
    local ok, data = pcall(vim.json.decode, res.code == 0 and res.stdout or "")
    return ok and data or nil
end

---@class lib.rex.Block
---@field session string
---@field window string? nil while detached
---@field label string
---@field placed boolean in a window, not detached

---@param block string
---@return lib.rex.Block? nil once the block is gone
function M.inspect(block)
    local info = json({ "rex", "block", "inspect", "-s", block, block, "--json" })
    if not info then
        return nil
    end
    return {
        session = info.session_id,
        window = info.block.window_id,
        label = info.block.label or "",
        placed = info.block.placement == "placed",
    }
end

---Calls a method of Rex's API on the block's session.
---@param block string
---@param method string such as session.detach_block
---@param params table everything but session_id
---@return boolean
function M.api(block, method, params)
    local info = M.inspect(block)
    if not info then
        return false
    end
    params = vim.tbl_extend("force", params, { session_id = info.session })
    local res = vim.system({ "rex", "api", "call", method, vim.json.encode(params) }, { text = true }):wait()
    if res.code ~= 0 then
        vim.notify("rex: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR)
    end
    return res.code == 0
end

---Runs an action from ~/.config/rex/config/ for this nvim's pane, without waiting for it.
---@param action string
---@param args? table<string, string|number|boolean>
function M.run(action, args)
    local cmd = { "rex", "do", action, "-b", vim.env.REX_BLOCK }
    for k, v in pairs(args or {}) do
        table.insert(cmd, k .. "=" .. tostring(v))
    end
    system(cmd)
end

---@return string? the window this nvim runs in
function M.tab_id()
    local info = M.inspect(assert(M.pane_id()))
    return info and info.window
end

---@param block string
function M.focus(block) system({ "rex", "focus", "-s", block, block }) end

---@param block string
---@return boolean the block is its window's focused block
function M.focused(block)
    local info = M.inspect(block)
    local window = info and info.window and json({ "rex", "window", "inspect", "-s", block, info.window, "--json" })
    return window ~= nil and window.focused_block_id == block
end

---Presses Enter in the block once the last lines of its screen show `match`.
---@param block string
---@param match string
---@param on_done fun()
---@param on_timeout fun()
local function enter_when(block, match, on_done, on_timeout)
    local poll = [[for _ in $(seq 30); do
        rex capture -s "$1" -b "$1" --unwrap --trim | tail -n 30 | grep -qF -- "$2" && exec rex send-key -s "$1" -b "$1" enter
        sleep 0.1
    done
    exit 1]]
    vim.system({ "sh", "-c", poll, "sh", block, match }, {}, function(res)
        vim.schedule(res.code == 0 and on_done or on_timeout)
    end)
end

---@param block string
---@param match string
---@param on_timeout fun()
function M.enter_when_shown(block, match, on_timeout) enter_when(block, match, function() end, on_timeout) end

---Types the text into Claude's prompt and submits it. Enter waits for the text
---to show, because an Enter sent while Claude is still redrawing is lost.
---@param block string
---@param text string
---@param on_success? fun()
function M.submit_prompt(block, text, on_success)
    local first = vim.trim(text):match("^[^\n]*"):sub(1, 30)
    system({ "rex", "send", "-s", block, "-b", block, text }, function()
        enter_when(
            block,
            first,
            on_success or function() end,
            function() vim.notify("Claude didn't show the prompt; press Enter there", vim.log.levels.WARN) end
        )
    end)
end

---@param block string
---@return lib.Pane?
function M.pane(block)
    local info = M.inspect(block)
    if not info then
        return nil
    end
    local call = { "rex", "block", "call", "-s", block, "-b", block }
    local fg = (json(vim.list_extend(vim.list_slice(call), { "process" })) or {}).foreground or {}
    local records = (json(vim.list_extend(vim.list_slice(call), { "program_status" })) or {}).records or {}
    -- A record outlives its program; only the foreground process's counts
    local is_claude = vim.fs.basename(fg.argv0 or "") == "claude"
    for _, record in ipairs(records) do
        is_claude = is_claude or (record.app == "claude-code" and vim.tbl_get(record, "owner", "pid") == fg.pid)
    end
    return { id = block, tab = info.window, is_claude = is_claude, title = info.label, cwd = fg.cwd or "" }
end

---@param on_result fun(session: string?, window: string?)
function M.labels(on_result)
    vim.schedule(function()
        local block = assert(M.pane_id())
        local info = M.inspect(block)
        if not info then
            return
        end
        local session
        for _, s in ipairs((json({ "rex", "ls", "--json" }) or {}).sessions or {}) do
            if s.session_id == info.session then
                session = s.label
            end
        end
        local window = info.window and json({ "rex", "window", "inspect", "-s", block, info.window, "--json" })
        on_result(session, window and window.label)
    end)
end

return M
