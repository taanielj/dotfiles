-- Returns the module for the multiplexer whose pane this nvim runs in: the
-- herdr TUI (lib/herdr.lua), the Herdr app (lib/herdr_app.lua) or Rex
-- (lib/rex.lua). The modules answer the same calls.
---@return (table|nil) nil outside all three
return function()
    for _, name in ipairs({ "lib.herdr", "lib.herdr_app", "lib.rex" }) do
        local host = require(name)
        if host.inside() then
            return host
        end
    end
    return nil
end
