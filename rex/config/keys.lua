-- The keymap, migrated from the Herdr app (~/git/dotfiles/herdr/app/keys.json, the main
-- source), the Herdr TUI, tmux, Ghostty, kitty and WezTerm. The actions it names that
-- aren't Rex's own come from the other config modules.
--
-- Karabiner swaps the modifiers per keyboard: physical Ctrl sends cmd and, on most
-- keyboards, physical Option sends ctrl. The prefix is ctrl+space as in tmux and the Herdr
-- TUI, and cmd+space as in the Herdr app; see the end of the prefix section.
--
-- cmd+letter sends the letter's control byte, as in the Herdr app, kitty, Ghostty and
-- WezTerm. cmd+m and cmd+q keep their macOS actions.
local LETTER = require("config.util").LETTER

-- hjkl (config/nav.lua): Herdr app keys.json "cmd-h" … "alt-shift-l"
for dir, letter in pairs(LETTER) do
    rex.bind("cmd+" .. letter, "nav", { direction = dir })
    rex.bind("shift+cmd+" .. letter, "nav_window", { direction = dir })
    rex.bind("alt+" .. letter, "resize", { direction = dir })
    rex.bind("alt+shift+" .. letter, "resize", { direction = dir, fine = true })
end

-- Prefix sequences: ctrl+space, then a key (tmux, Herdr TUI, Herdr app "cmd-space …")
rex.bind("ctrl+space>ctrl+space", "pane.send_key", { key = "ctrl+space" })
rex.bind("ctrl+space>'", "pane.split", { direction = "down" })
rex.bind("ctrl+space>shift+'", "pane.split", { direction = "right" })
rex.bind("ctrl+space>-", "pane.split", { direction = "down" })
rex.bind("ctrl+space>v", "pane.split", { direction = "right" })
rex.bind("ctrl+space>shift+r", "client.config.reload")
rex.bind("ctrl+space>shift+x", "client.tab.close")
rex.bind("ctrl+space>shift+7", "client.tab.close")
rex.bind("ctrl+space>shift+b", "pane.move_to_new_tab")
rex.bind("ctrl+space>p", "client.tab.previous")
rex.bind("ctrl+space>n", "client.tab.next")
rex.bind("ctrl+space>c", "client.tab.new")
rex.bind("ctrl+space>shift+w", "session.rename")
rex.bind("ctrl+space>shift+4", "session.rename")
rex.bind("ctrl+space>shift+t", "client.tab.rename")
rex.bind("ctrl+space>,", "client.tab.rename")
rex.bind("ctrl+space>w", "session.switch")
rex.bind("ctrl+space>s", "session.switch")
rex.bind("ctrl+space>shift+f", "session.switch")
rex.bind("ctrl+space>f", "pane.go_to")
rex.bind("ctrl+space>shift+s", "client.settings")
rex.bind("ctrl+space>shift+n", "session.new")
rex.bind("ctrl+space>shift+d", "session.close")
rex.bind("ctrl+space>x", "close_pane")
rex.bind("ctrl+space>z", "pane.zoom")
rex.bind("ctrl+space>space", "layout_next")
rex.bind("ctrl+space>b", "client.sidebar.toggle")
rex.bind("ctrl+space>e", "client.sidebar.activity.toggle")
rex.bind("ctrl+space>[", "pane.copy_mode.enter")
rex.bind("ctrl+space>tab", "client.navigate.back") -- tmux `bind-key Tab switch-client -l`
rex.bind("ctrl+space>g", "lazygit")
rex.bind("ctrl+space>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+space>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+space>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+space>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+space>shift+h", "pane.move", { direction = "left" })
rex.bind("ctrl+space>shift+j", "pane.move", { direction = "down" })
rex.bind("ctrl+space>shift+k", "pane.move", { direction = "up" })
rex.bind("ctrl+space>shift+l", "pane.move", { direction = "right" })
for i = 1, 9 do
    rex.bind("ctrl+space>" .. i, "client.tab.goto", { index = i })
end

-- tmux `bind -r J/K`: ctrl+space, r repeats them until enter or escape
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+space>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/shift+j", "pane.move", { direction = "down" })
rex.bind("repeat/shift+k", "pane.move", { direction = "up" })

-- Physical Ctrl+Space sends cmd+space (Karabiner). Ghostty, kitty and WezTerm turn it into
-- ctrl+space for tmux and the Herdr TUI, and the Herdr app's prefix is cmd-space. Every
-- prefix sequence above works on cmd+space too, and cmd+space twice sends ctrl+space.
for _, b in ipairs(rex.bindings()) do
    if b.mode == nil and b.action and b.key:sub(1, #"ctrl+space>") == "ctrl+space>" then
        rex.bind("cmd+space>" .. b.key:sub(#"ctrl+space>" + 1), b.action, b.args)
    end
end
rex.bind("cmd+space>cmd+space", "pane.send_key", { key = "ctrl+space" })

-- Tabs, sessions and panes without the prefix
-- alt+up/down switch tabs, which the sidebar lists vertically. alt+left/right reach the
-- shell as word jumps. alt+cmd+[ and ] switch sessions.
rex.bind("alt+up", "client.tab.previous")
rex.bind("alt+down", "client.tab.next")
rex.bind("alt+cmd+[", "session.previous")
rex.bind("alt+cmd+]", "session.next")
rex.bind("cmd+9", "client.tab.goto", { index = 9 })
rex.bind("f2", "client.tab.rename")
rex.bind("shift+f2", "session.rename")
rex.bind("shift+cmd+w", "close_pane")
rex.bind("alt+`", "pane.focus_next")

-- Clipboard, find, scrolling, fonts, config
rex.bind("shift+cmd+v", "pane.paste")
rex.bind("shift+cmd+c", "pane.copy")
rex.bind("shift+cmd+f", "client.find.open")
rex.bind("ctrl+cmd+,", "client.config.reload")
rex.bind("shift+pageup", "client.scroll.pages", { count = -0.5 })
rex.bind("shift+pagedown", "client.scroll.pages", { count = 0.5 })
rex.bind("ctrl+shift+=", "client.font.increase")
rex.bind("ctrl+shift+-", "client.font.decrease")
rex.bind("shift+cmd+-", "client.font.decrease")
rex.bind("ctrl+shift+backspace", "client.font.reset")

-- cmd+key sends ctrl+key (Herdr app keys.json "terminal")
for _, key in ipairs({
    "a", "b", "c", "d", "e", "f", "g", "i", "n", "o", "p", "r", "s", "t", "u", "v", "w", "x",
    "y", "z", "/", "\\", "'", "delete", "left", "right", "up", "down",
}) do
    rex.bind("cmd+" .. key, "pane.send_key", { key = "ctrl+" .. key })
end
for _, key in ipairs({ "'", "left", "right", "up", "down" }) do
    rex.bind("shift+cmd+" .. key, "pane.send_key", { key = "ctrl+shift+" .. key })
end
rex.bind("cmd+backspace", "pane.send_key", { key = "ctrl+w" })
rex.bind("alt+backspace", "pane.send_key", { key = "ctrl+w" })
