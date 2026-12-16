-- Titles the Rex pane with the repo's folder name, else the cwd's, plus the branch when it
-- isn't the repo's default (origin/HEAD, else main or master). A worktree takes its main
-- checkout's name: scoro-base-2639525 shows as scoro-base. zshrc's _rex_title shares the
-- branch rule.
local M = {}

local function git(cwd, args, on_done)
    vim.system(vim.list_extend({ "git" }, args), { cwd = cwd, text = true }, function(r)
        on_done(r.code == 0 and vim.trim(r.stdout) or nil)
    end)
end

local function set_title(cwd, title)
    git(cwd, { "symbolic-ref", "-q", "--short", "HEAD" }, function(branch)
        git(cwd, { "symbolic-ref", "-q", "--short", "refs/remotes/origin/HEAD" }, function(default)
            local is_default = default and branch == default:gsub("^origin/", "")
                or not default and (branch == "main" or branch == "master")
            if branch and not is_default then
                title = title .. " · " .. branch
            end
            vim.schedule(function()
                vim.o.titlestring = title:gsub("%%", "%%%%")
            end)
        end)
    end)
end

function M.refresh()
    local cwd = vim.fn.getcwd()
    git(cwd, { "rev-parse", "--path-format=absolute", "--git-common-dir" }, function(common_dir)
        -- The common dir is the main checkout's .git. A bare repo has no checkout: keep the cwd
        local repo = common_dir and vim.fs.basename(common_dir) == ".git" and vim.fs.dirname(common_dir)
        set_title(cwd, vim.fs.basename(repo or cwd))
    end)
end

function M.setup()
    vim.o.title = true
    M.refresh()
    -- FocusGained and TermLeave catch a checkout made in another pane or in lazygit
    vim.api.nvim_create_autocmd({ "DirChanged", "FocusGained", "TermLeave", "BufEnter" }, {
        group = vim.api.nvim_create_augroup("rex_title", {}),
        callback = M.refresh,
    })
end

return M
