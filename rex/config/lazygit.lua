-- lazygit in a floating layer, gone when lazygit quits, like the Herdr app's dialog
-- (herdr/app/mods/keys/dialogs.js).
local util = require("config.util")

-- The config files zshrc.zsh hands lazygit via LG_CONFIG_FILE, passed as a flag so
-- lazygit starts without an interactive zsh. Rex's default shell mode still gives it the
-- login PATH (git, nvim); shell = "none" would leave only the server's bare PATH.
local function config_files()
    local dir = os.getenv("HOME") .. "/.config/lazygit/"
    local files = {}
    for _, name in ipairs({ "config.yml", "config.local.yml" }) do
        local f = io.open(dir .. name)
        if f then
            f:close()
            table.insert(files, dir .. name)
        end
    end
    return files
end

-- The config file gets no events, so a `rex do` script waits for the layer's block to
-- close and focuses the pane lazygit was opened from; Rex would pick another pane.
-- -s gives the script the origin's session, which it lacks when started from here.
local REFOCUS = [[
rex.wait("block_closed", { block_id = rex.args.block })
rex.session.focus_block({ block_id = rex.args.origin })
]]

-- lazygit sets no title, and Rex's own reads "Git Changes ~/full/path". Title it the way
-- zshrc's _rex_title names a repo: its main checkout's folder, else the cwd's, then any
-- branch that isn't the default.
local TITLED = [=[
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
[[ $common == */.git ]] && repo=${common:h:t} || repo=${PWD:t}
# The branch when it isn't the default, as zshrc's _rex_branch decides
if branch=$(git symbolic-ref -q --short HEAD 2>/dev/null); then
    default=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
    [[ $branch == ${${default#origin/}:-(main|master)} ]] || repo+=" · $branch"
fi
# Rex drops a title set by a program that has since left, and an exec'd zsh counts as
# one: write it once lazygit runs, which keeps the pid
tty=$TTY
{ sleep 0.3; print -rn -- $'\e]2;'"Git Changes · $repo"$'\a' >$tty } &!
exec "$@"
]=]

rex.action({
    name = "lazygit",
    title = "lazygit",
    description = "cwd defaults to the focused pane's; nvim's <leader>gg passes its own (nvim/lua/ui/lazygit.lua).",
    args = { cwd = "string?" },
    run = function(ctx, args)
        local cwd = args and args.cwd
        if not cwd then
            local fg = util.foreground(ctx.block_id)
            cwd = fg and fg.cwd
        end
        local command = { "/bin/zsh", "-c", TITLED, "zsh", "lazygit" }
        local files = config_files()
        if #files > 0 then
            table.insert(command, "--use-config-file")
            table.insert(command, table.concat(files, ","))
        end
        local layer, err = rex.session.new_layer({
            bounds = { 0.05, 0.05, 0.9, 0.9 },
            focus = true,
            layout = rex.layout.block({
                flavor = util.TERMINAL .. ".shell",
                options = { command = command, cwd = cwd },
            }),
        })
        if err then error(err) end
        -- A login zsh puts rex on PATH; the server's own PATH lacks it.
        util.check(rex.exec.start({
            "/bin/zsh", "-lc", 'exec rex do -s "$2" -e "$0" block="$1" origin="$2"',
            REFOCUS, layer.block_ids[1], ctx.block_id,
        }, { detach = true }))
    end,
})
