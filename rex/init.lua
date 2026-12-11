-- Rex config. Each module under config/ holds one concern:
-- - config/util.lua: block and layout-tree helpers the others share
-- - config/hammerspoon.lua: runs Lua in Hammerspoon to focus and resize macOS windows
-- - config/nav.lua: cmd+hjkl focus and alt+hjkl resize across nvim, Rex panes and macOS
--   windows
-- - config/panes.lua: close_pane, and layout_next for prefix+space
-- - config/lazygit.lua: lazygit in a floating layer for prefix+g and nvim's <leader>gg
-- - config/keys.lua: the keymap. It loads after the actions it binds, and it mirrors
--   every prefix sequence onto cmd+space once they're all bound.

require("config.nav")
require("config.panes")
require("config.lazygit")
require("config.keys")

-- Browser panes on shift+cmd+b (github.com/acoyfellow/rexweb, ~/.config/rex/rexweb)
require("rexweb").setup{}
