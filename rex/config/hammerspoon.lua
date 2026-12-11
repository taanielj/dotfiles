-- Runs Lua in Hammerspoon (~/git/dotfiles/hammerspoon/init.lua), which focuses and
-- resizes macOS windows: focusWindow(dir), resizeWindow(dir, step).

---@param code string
---@return boolean Hammerspoon ran the code and it returned true
return function(code)
    -- `hs` hangs while Hammerspoon isn't running. Launch it and let this press do nothing.
    if not rex.exec({ "pgrep", "-xq", "Hammerspoon" }).ok then
        rex.exec({ "open", "-g", "-a", "Hammerspoon" })
        return false
    end
    local r = rex.exec({ "/opt/homebrew/bin/hs", "-c", code }, { timeout = 2 })
    return r ~= nil and r.ok and r.stdout:match("^%s*true%s*$") ~= nil
end
