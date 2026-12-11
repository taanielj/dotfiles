-- claudecode.nvim's terminal provider inside Rex. Claude runs in a Rex pane
-- below this nvim, as lib/claude_app_terminal.lua does inside the Herdr app.
-- Hiding detaches the pane from its window; Claude keeps running.
local rex = require("lib.rex")

local M = {}

---@type string? the block of this nvim's Claude
local block

local function nvim_block() return assert(rex.pane_id()) end

---@return lib.rex.Block?
local function info()
    local found = block and rex.inspect(block)
    if not found then
        block = nil
    end
    return found or nil
end

local function placed()
    local found = info()
    return found ~= nil and found.placed
end

local function show(focus)
    if not placed() then
        rex.api(block, "session.move_block", {
            block_id = block,
            anchor_block_id = nvim_block(),
            direction = "vertical",
            side = "after",
        })
    end
    rex.focus(focus == false and nvim_block() or block)
end

local function hide() rex.api(block, "session.detach_block", { block_id = block }) end

function M.setup() end

---@param cmd string
---@param env table<string, string>
---@param _ table
---@param focus boolean?
function M.open(cmd, env, _, focus)
    if info() then
        return show(focus)
    end
    local nvim = nvim_block()
    -- The pane gets the login shell's environment, as when Claude is typed at a prompt
    local argv = {
        "rex", "split", "-s", nvim, "-b", nvim, "--split", "below", "--interactive",
        "--cwd", vim.fn.getcwd(), "--focus=" .. tostring(focus ~= false), "--json",
    }
    -- Claude finds nvim's lock file in $CLAUDE_CONFIG_DIR/ide/, which direnv sets per directory
    env = vim.tbl_extend("keep", env, { CLAUDE_CONFIG_DIR = vim.env.CLAUDE_CONFIG_DIR })
    for key, value in pairs(env) do
        vim.list_extend(argv, { "--env", key .. "=" .. value })
    end
    table.insert(argv, "--")
    vim.list_extend(argv, require("claudecode.utils").parse_command(cmd))
    local res = vim.system(argv, { text = true }):wait()
    local ok, made = pcall(vim.json.decode, res.code == 0 and res.stdout or "")
    if not ok then
        vim.notify("rex split: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR)
        return
    end
    block = made.block_ids[1]
end

function M.close()
    if info() then
        rex.api(block, "block.close", { block_id = block })
        block = nil
    end
end

function M.simple_toggle(cmd, env, config)
    if placed() then
        hide()
    else
        M.open(cmd, env, config)
    end
end

function M.focus_toggle(cmd, env, config)
    if placed() and rex.focused(block) then
        hide()
    else
        M.open(cmd, env, config)
    end
end

function M.get_active_bufnr() return nil end

function M.is_available() return rex.inside() end

return M
