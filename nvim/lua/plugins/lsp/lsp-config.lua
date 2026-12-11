return {
    {
        "folke/lazydev.nvim",
        ft = "lua",
        opts = {
            library = {
                { path = "${3rd}/luv/library", words = { "vim%.uv" } },
                { path = "snacks.nvim", words = { "Snacks" } },
            },
        },
    },
    {
        "neovim/nvim-lspconfig",
        event = "VeryLazy",
        dependencies = {
            { "mason-org/mason.nvim", opts = {} },
            {
                "j-hui/fidget.nvim",
                opts = {
                    progress = {
                        suppress_on_insert = true,
                        ignore_done_already = true,
                        ignore_empty_message = true,
                        ignore = { "pyright", "sonarlint.nvim", "ruff" },
                    },
                },
            },
            "mason-org/mason-lspconfig.nvim",
            {
                "WhoIsSethDaniel/mason-tool-installer.nvim",
                opts = {
                    start_delay = 3000,
                    ensure_installed = {
                        "stylua",
                        "shfmt",
                        "prettier",
                        "sqlfmt",
                        "buf", -- Protobuf
                        "checkmake", -- Makefile linter
                        "shellcheck",
                        "sonarlint-language-server",
                    },
                },
            },
        },
        config = function()
            -- vim.lsp.buf.document_highlight() applies the reply without checking
            -- that the buffer still exists, which errors when it was wiped mid-request.
            local function highlight_references(ev)
                local method = vim.lsp.protocol.Methods.textDocument_documentHighlight
                vim.lsp.buf_request(
                    ev.buf,
                    method,
                    function(client) return vim.lsp.util.make_position_params(0, client.offset_encoding) end,
                    function(err, result, ctx)
                        local client = vim.lsp.get_client_by_id(ctx.client_id)
                        if err or not result or not client or not vim.api.nvim_buf_is_valid(ctx.bufnr) then
                            return
                        end
                        vim.lsp.util.buf_highlight_references(ctx.bufnr, result, client.offset_encoding)
                    end
                )
            end

            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("lsp-attach", { clear = true }),
                callback = function(event)
                    local map = require("lib.keymap").buffer_mapper(event.buf, "LSP: ")

                    -- sonarlint attaches to Java buffers long before jdtls, and telescope then
                    -- blames the server for not supporting the method.
                    local function jdtls_missing()
                        return vim.bo.filetype == "java"
                            and not require("lsp.scala").is_project()
                            and #vim.lsp.get_clients({ bufnr = 0, name = "jdtls" }) == 0
                    end

                    local function builtin(picker)
                        return function()
                            if vim.startswith(picker, "lsp_") and jdtls_missing() then
                                vim.notify("jdtls hasn't loaded", vim.log.levels.WARN)
                                return
                            end
                            require("telescope.builtin")[picker]()
                        end
                    end
                    map("n", "gd", builtin("lsp_definitions"), "Go to definition")
                    map("n", "gi", builtin("lsp_implementations"), "Go to implementation")
                    map("n", "gr", builtin("lsp_references"), "Find references", { nowait = true })
                    map("n", "<leader>lk", builtin("lsp_incoming_calls"), "Callers")
                    map("n", "<leader>lj", builtin("lsp_outgoing_calls"), "Callees")
                    map("n", "gs", builtin("lsp_document_symbols"), "Document symbols")
                    map("n", "<leader>lt", builtin("lsp_type_definitions"), "Go to type definition")
                    map("n", "<leader>lw", builtin("lsp_workspace_symbols"), "Workspace symbols")
                    map("n", "<leader>lq", builtin("diagnostics"), "Search diagnostics")
                    map("n", "gD", vim.lsp.buf.declaration, "Go to declaration")
                    map(
                        "n",
                        "<leader>lr",
                        function() return ":IncRename " .. vim.fn.expand("<cword>") end,
                        "Rename symbol",
                        { expr = true }
                    )
                    map("n", "<leader>le", vim.diagnostic.open_float, "Show diagnostics")
                    map({ "n", "x" }, "<leader>la", vim.lsp.buf.code_action, "Code action")
                    map(
                        "n",
                        "<leader>ln",
                        function() vim.diagnostic.jump({ count = 1, float = true }) end,
                        "Next diagnostic"
                    )
                    map(
                        "n",
                        "<leader>lp",
                        function() vim.diagnostic.jump({ count = -1, float = true }) end,
                        "Previous diagnostic"
                    )
                    map("n", "<leader>lD", vim.diagnostic.setqflist, "Workspace diagnostics")
                    map(
                        "n",
                        "<leader>lE",
                        function() vim.diagnostic.setqflist({ severity = vim.diagnostic.severity.ERROR }) end,
                        "Workspace errors"
                    )
                    map(
                        "n",
                        "<leader>lW",
                        function() vim.diagnostic.setqflist({ severity = vim.diagnostic.severity.WARN }) end,
                        "Workspace warnings"
                    )
                    map("n", "<leader>ld", vim.diagnostic.setloclist, "Buffer diagnostics")

                    local client = vim.lsp.get_client_by_id(event.data.client_id)

                    if client and client.name == "marksman" then
                        require("lsp.marksman_sync").attach(client)
                    end

                    if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_documentHighlight) then
                        local highlight_augroup = vim.api.nvim_create_augroup("lsp-highlight", { clear = false })
                        vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
                            buffer = event.buf,
                            group = highlight_augroup,
                            callback = highlight_references,
                        })
                        vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
                            buffer = event.buf,
                            group = highlight_augroup,
                            callback = vim.lsp.buf.clear_references,
                        })
                        vim.api.nvim_create_autocmd("LspDetach", {
                            group = vim.api.nvim_create_augroup("lsp-detach", { clear = true }),
                            callback = function(event2)
                                vim.lsp.buf.clear_references()
                                vim.api.nvim_clear_autocmds({ group = "lsp-highlight", buffer = event2.buf })
                            end,
                        })
                    end

                    if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_inlayHint) then
                        map(
                            "n",
                            "<leader>lh",
                            function()
                                vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }))
                            end,
                            "Toggle inlay hints"
                        )
                    end
                end,
            })

            vim.lsp.config("*", { capabilities = require("lsp.capabilities").get() })

            local servers = {
                lua_ls = {
                    settings = {
                        Lua = {
                            runtime = { version = "LuaJIT" },
                            -- lazydev supplies the library, so lua_ls needs no
                            -- third-party workspace directories
                            workspace = { checkThirdParty = false },
                            completion = { callSnippet = "Replace" },
                        },
                    },
                },
                pyright = {
                    settings = {
                        python = {
                            analysis = {
                                typeCheckingMode = "standard",
                                diagnosticSeverityOverrides = {
                                    reportUnusedFunction = "information",
                                    reportUnusedExpression = "information",
                                },
                            },
                        },
                    },
                },
                -- lineLength applies only to projects without a ruff.toml or
                -- pyproject.toml
                ruff = {
                    init_options = { settings = { configurationPreference = "filesystemFirst", lineLength = 120 } },
                },
                html = {},
                bashls = { filetypes = { "sh", "zsh", "bash" } },
                marksman = {},
                dockerls = {},
                gopls = {
                    settings = { gopls = {} },
                    before_init = function(_, config)
                        -- `local` is goimports -local. before_init mutates settings.gopls
                        -- in place, because the client holds its settings reference
                        -- before before_init runs.
                        config.settings.gopls["local"] = require("lsp.go").module(config.root_dir)
                    end,
                },
                eslint = {},
                cssls = {},
                terraformls = {},
                -- PHP requests go to one server each: Intelephense navigates, completes and lists symbols,
                -- phpactor renames, finds implementations and reports PHPStan and phpcs.
                -- Intelephense's free tier has no rename or implementation.
                intelephense = {
                    settings = {
                        intelephense = {
                            diagnostics = { enable = false },
                            format = { enable = false },
                        },
                    },
                    on_init = function(client)
                        local caps = client.server_capabilities
                        caps.renameProvider = nil
                        caps.implementationProvider = nil
                    end,
                },
                phpactor = {
                    on_init = function(client)
                        local caps = client.server_capabilities
                        caps.definitionProvider = nil
                        caps.referencesProvider = nil
                        caps.hoverProvider = nil
                        caps.completionProvider = nil
                        caps.signatureHelpProvider = nil
                        caps.documentHighlightProvider = nil
                        caps.documentSymbolProvider = nil
                        caps.workspaceSymbolProvider = nil
                    end,
                },
            }

            for name, cfg in pairs(servers) do
                vim.lsp.config(name, cfg)
                vim.lsp.enable(name)
            end

            -- mason-lspconfig has no metals package to install
            local ensure_installed = vim.tbl_keys(servers)
            table.insert(ensure_installed, "jdtls")
            -- automatic_enable also enables installed servers with no entry above,
            -- such as stylua. nvim-jdtls starts jdtls itself.
            require("mason-lspconfig").setup({
                ensure_installed = ensure_installed,
                automatic_enable = { exclude = { "jdtls" } },
            })

            local icons = require("lib.icons")
            vim.diagnostic.config({
                signs = {
                    text = {
                        [vim.diagnostic.severity.ERROR] = icons.error .. " ",
                        [vim.diagnostic.severity.WARN] = icons.warning .. " ",
                        [vim.diagnostic.severity.INFO] = icons.info .. " ",
                        [vim.diagnostic.severity.HINT] = icons.hint .. " ",
                    },
                },
                virtual_text = {
                    prefix = "●",
                    format = function(diagnostic)
                        if not diagnostic.source then
                            return diagnostic.message
                        end
                        return string.format("%s %s", diagnostic.source, diagnostic.message)
                    end,
                },
            })
        end,
    },
}
