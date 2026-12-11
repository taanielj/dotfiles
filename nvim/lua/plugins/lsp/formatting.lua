local prettier = {
    "javascript",
    "javascriptreact",
    "typescript",
    "typescriptreact",
    "vue",
    "svelte",
    "astro",
    "css",
    "scss",
    "less",
    "html",
    "htmlangular",
    "handlebars",
    "json",
    "json5",
    "jsonc",
    "yaml",
    "markdown",
    "markdown.mdx",
    "graphql",
}

local formatters_by_ft = {
    lua = { "stylua" },
    sh = { "shfmt" },
    bash = { "shfmt" },
    zsh = { "shfmt" },
    proto = { "buf" },
    sql = { "sqlfmt" },
    jinja = { "sqlfmt" },
    go = { "golangci-lint" },
    -- a project's google or palantir format; otherwise jdtls, with the project's Eclipse profile if it has one
    java = function(bufnr)
        local format = require("lsp.java_format").resolve(bufnr)
        return format and format.cli and { format.cli } or {}
    end,
    -- phpactor formats PHP but leaves whitespace-only lines
    php = { "trim_whitespace", lsp_format = "first" },
}
for _, ft in ipairs(prettier) do
    formatters_by_ft[ft] = { "prettier" }
end

return {
    {
        -- Runs through lsp/format.lua. The LSP formats only where no tool is listed, or where lsp_format says so.
        "stevearc/conform.nvim",
        cmd = "ConformInfo",
        opts = {
            formatters_by_ft = formatters_by_ft,
            default_format_opts = { lsp_format = "fallback" },
            formatters = {
                prettier = {
                    -- Prettier also skips what .gitignore lists, and hands such a file back unchanged
                    prepend_args = function(_, ctx)
                        local args = { "--ignore-path", ".prettierignore" }
                        if vim.bo[ctx.buf].filetype:match("^markdown") then
                            vim.list_extend(args, { "--prose-wrap", "never", "--print-width", "120" })
                        end
                        return args
                    end,
                },
            },
        },
    },
    {
        "mfussenegger/nvim-lint",
        -- shellcheck rejects zsh, so zsh is formatted but not linted
        ft = { "make", "sh", "bash", "go" },
        config = function()
            require("lint").linters_by_ft = {
                make = { "checkmake" },
                sh = { "shellcheck" },
                bash = { "shellcheck" },
                go = { "golangcilint" },
            }
            vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
                group = vim.api.nvim_create_augroup("lint", { clear = true }),
                callback = function() require("lint").try_lint() end,
            })
        end,
    },
}
