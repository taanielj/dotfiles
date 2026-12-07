-- Moves focus to the macOS window in a direction (cmd+hjkl) and resizes the
-- focused window (alt+hjkl, alt+shift+hjkl for one percent of the screen).
-- - The keys are off while a window running herdr, the Herdr app or Rex is in
--   front. The terminals send cmd+hjkl to herdr as ctrl+hjkl, and the Herdr app
--   and Rex (~/.config/rex/init.lua) bind cmd+hjkl themselves.
-- - herdr, the Herdr app, Rex and nvim call focusWindow and resizeWindow through
--   `hs -c` when they have no pane in that direction.

require("hs.ipc") -- serves the hs command the cask links into /opt/homebrew/bin
hs.autoLaunch(true)
hs.accessibilityState(true) -- asks for Accessibility access until it is granted
hs.window.animationDuration = 0

-- Every watcher and tap is stored in this global table, because garbage
-- collection stops one that nothing references.
keepAlive = {}

-- Reload on save. The watcher starts before anything that could error. An error
-- further down leaves the watcher running.
-- The watcher watches the directory of the symlink's target, because saves go
-- there and not to hs.configdir.
local configFile = hs.fs.pathToAbsolute(hs.configdir .. "/init.lua")
keepAlive.configWatcher = hs.pathwatcher
    .new(configFile:match("^(.*)/"), function()
        -- A file that fails to parse keeps the running config and shows the error
        local _, err = loadfile(configFile)
        if err then hs.showError(err) else hs.reload() end
    end)
    :start()

local TERMINALS = { "Ghostty", "kitty" }
local HERDR_TITLE = "herdr · " -- how herdr's ui.window_title (herdr/tui/config.toml) starts
local HERDR_APP = "dev.herdr.app" -- the Herdr desktop app's bundle id (herdr/app/)
local REX_APP = "com.superlogical.rex" -- Rex's bundle id
local STEP = 0.05 -- fraction of the screen per resize press
local FINE_STEP = 0.01
local TOUCH = 10 -- px; windows this close share a border

---@param win? hs.window
---@return boolean herdr, the Herdr app or Rex runs the window, and gets the keys first
local function runsHerdr(win)
    local app = win and win:application()
    if app == nil then return false end
    if app:bundleID() == HERDR_APP or app:bundleID() == REX_APP then return true end
    return hs.fnutils.contains(TERMINALS, app:name()) and win:title():sub(1, #HERDR_TITLE) == HERDR_TITLE
end

local WINDOWS_TO = {
    left = "windowsToWest",
    right = "windowsToEast",
    up = "windowsToNorth",
    down = "windowsToSouth",
}

---Focus the nearest unoccluded window in a direction.
---@param dir "left"|"down"|"up"|"right"
---@return boolean focused false when there is no window that way
function focusWindow(dir)
    local win = hs.window.focusedWindow()
    local target = win and win[WINDOWS_TO[dir]](win, nil, true, true)[1]
    if not target then return false end
    target:focus()
    -- Activating an app raises its last key window over the target, for example
    -- with two Zen windows open. A second focus after the app is in front keeps
    -- the target on top.
    hs.timer.doAfter(0, function() target:focus() end)
    return true
end

local function overlaps(a, b, pos, size) return a[pos] < b[pos] + b[size] and b[pos] < a[pos] + a[size] end

---Move a border of the focused window in a direction, like smart-splits.
---@param dir "left"|"down"|"up"|"right"
---@param step? number fraction of the screen, STEP by default
---@param presses? number times to apply the step, 1 by default
---@return boolean resized false when no window has focus or the border is at the screen's side
function resizeWindow(dir, step, presses)
    local win = hs.window.focusedWindow()
    if not win then return false end
    local horizontal = dir == "left" or dir == "right"
    local pos, size, cross, crossSize = "x", "w", "y", "h"
    if not horizontal then pos, size, cross, crossSize = "y", "h", "x", "w" end

    local f, s = win:frame(), win:screen():frame()
    local movesRightOrBottom = f[pos] + f[size] < s[pos] + s[size] - TOUCH
    local border = movesRightOrBottom and f[pos] + f[size] or f[pos]
    local delta = s[size] * (step or STEP) * (presses or 1) * ((dir == "left" or dir == "up") and -1 or 1)
    delta = math.max(s[pos], math.min(s[pos] + s[size], border + delta)) - border
    if delta == 0 then return false end

    -- A window that shares the moved border is resized with it
    for _, other in ipairs(hs.window.visibleWindows()) do
        local o = other:frame()
        if other ~= win and other:isStandard() and overlaps(f, o, cross, crossSize) then
            if movesRightOrBottom and math.abs(o[pos] - border) <= TOUCH then
                o[pos], o[size] = o[pos] + delta, o[size] - delta
                other:setFrame(o)
            elseif not movesRightOrBottom and math.abs(o[pos] + o[size] - border) <= TOUCH then
                o[size] = o[size] + delta
                other:setFrame(o)
            end
        end
    end

    if movesRightOrBottom then
        f[size] = f[size] + delta
    else
        f[pos], f[size] = f[pos] + delta, f[size] - delta
    end
    win:setFrame(f)
    return true
end

local DIRS = { h = "left", j = "down", k = "up", l = "right" }
-- With no window that way, cmd+j and cmd+k reach the app (Slack's cmd+k).
-- cmd+h would hide the app. h and l always focus.
local PASS_THROUGH = { j = true, k = true }

local focusKeyCodes = {}
for key in pairs(DIRS) do focusKeyCodes[hs.keycodes.map[key]] = key end

keepAlive.focusTap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(event)
    local key = focusKeyCodes[event:getKeyCode()]
    if not key or not event:getFlags():containExactly({ "cmd" }) then return false end
    return focusWindow(DIRS[key]) or not PASS_THROUGH[key]
end)

local hotkeys = {}
for key, dir in pairs(DIRS) do
    local resize = function() resizeWindow(dir) end
    table.insert(hotkeys, hs.hotkey.new({ "alt" }, key, resize, nil, resize))
    local fine = function() resizeWindow(dir, FINE_STEP) end
    table.insert(hotkeys, hs.hotkey.new({ "alt", "shift" }, key, fine, nil, fine))
end

local function follow()
    local on = not runsHerdr(hs.window.focusedWindow())
    for _, hotkey in ipairs(hotkeys) do
        if on then hotkey:enable() else hotkey:disable() end
    end
    if on then keepAlive.focusTap:start() else keepAlive.focusTap:stop() end
end

keepAlive.frontAppWatcher = hs.application.watcher
    .new(function(_, event)
        if event == hs.application.watcher.activated then follow() end
    end)
    :start()
keepAlive.terminalWindows = hs.window.filter
    .new(TERMINALS)
    :subscribe({ hs.window.filter.windowFocused, hs.window.filter.windowTitleChanged }, follow)
follow()
