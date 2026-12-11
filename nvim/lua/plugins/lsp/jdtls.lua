return {
    "mfussenegger/nvim-jdtls",
    ft = "java",
    opts = function()
        local jdtls_path = require("lib.mason").path("bin/jdtls")
        local project_name = vim.fn.fnamemodify(vim.fn.getcwd(), ":p:h:t")
        local workspace_dir = vim.fn.stdpath("cache") .. "/jdtls-workspaces/" .. project_name

        return {
            cmd = { jdtls_path, "-data", workspace_dir },
            -- nvim-jdtls starts jdtls with vim.lsp.start, which skips the vim.lsp.config("*") defaults
            capabilities = require("lsp.capabilities").get(),
            settings = {
                java = {
                    settings = { url = vim.fs.joinpath(vim.fn.stdpath("config"), "jdtls", "settings.prefs") },
                    signatureHelp = { enabled = true },
                    completion = {
                        favoriteStaticMembers = {
                            "org.assertj.core.api.Assertions.*",
                            "org.mockito.Mockito.*",
                            "org.mockito.ArgumentMatchers.*",
                        },
                    },
                    sources = {
                        organizeImports = {
                            starThreshold = 9999,
                            staticStarThreshold = 9999,
                        },
                    },
                },
            },
        }
    end,
    config = function(_, opts)
        vim.api.nvim_create_autocmd("FileType", {
            pattern = "java",
            callback = function(args)
                if require("lsp.scala").is_project() then
                    return
                end
                local config = vim.tbl_extend("force", opts, { root_dir = require("lsp.java").root(args.buf) })
                local format = require("lsp.java_format").resolve(args.buf)
                if format and format.eclipse then
                    config = vim.tbl_deep_extend("force", config, {
                        settings = { java = { format = { settings = { url = format.eclipse } } } },
                    })
                end
                require("jdtls").start_or_attach(config)
            end,
            group = vim.api.nvim_create_augroup("nvim-jdtls", { clear = true }),
        })
    end,
}
