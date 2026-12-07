-- Calls into Rex, whose terminals set REX_BLOCK. The actions live in
-- ~/.config/rex/init.lua.
local M = {}

-- A herdr TUI or Herdr app terminal running inside Rex handles the keys itself
function M.inside()
    return (vim.env.REX_BLOCK or "") ~= ""
        and not require("lib.herdr").inside()
        and not require("lib.herdr_app").inside()
end

---Runs an action from Rex's init.lua for this nvim's pane, without waiting for it.
---@param action string
---@param args? table<string, string|number|boolean>
function M.run(action, args)
    local cmd = { "rex", "do", action, "-b", vim.env.REX_BLOCK }
    for k, v in pairs(args or {}) do
        table.insert(cmd, k .. "=" .. tostring(v))
    end
    vim.system(cmd, { text = true }, function(res)
        if res.code ~= 0 then
            vim.schedule(function() vim.notify("rex: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR) end)
        end
    end)
end

return M
