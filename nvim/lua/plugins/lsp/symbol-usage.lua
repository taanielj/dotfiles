return {
    "Wansmer/symbol-usage.nvim",
    event = "LspAttach",
    opts = {
        vt_position = "textwidth",
        disable = { lsp = { "phpactor" } },
    },
}
