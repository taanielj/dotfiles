local live_preview_fork = vim.fs.normalize("~/git/live-preview.nvim")

return {
    {
        "MeanderingProgrammer/render-markdown.nvim",
        ft = "markdown",
        dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
        ---@module 'render-markdown'
        ---@diagnostic disable-next-line: missing-fields
        opts = {},
    },
    {
        "brianhuster/live-preview.nvim",
        -- local fork on branch edit-in-preview, which adds editing in the preview
        dir = live_preview_fork,
        cond = vim.fn.isdirectory(live_preview_fork) == 1,
        cmd = "LivePreview",
        config = function()
            -- the shared default port sends a second nvim's browser to the first nvim's server
            local probe = vim.uv.new_tcp()
            probe:bind("127.0.0.1", 0)
            local port = probe:getsockname().port
            probe:close()
            local opts = { port = port }
            -- Inside Rex the preview opens in a rexweb browser pane beside nvim's pane
            -- (github.com/acoyfellow/rexweb). Elsewhere it opens the default browser.
            local rexweb = vim.fn.exepath("rexweb")
            if require("lib.rex").inside() and rexweb ~= "" then
                opts.browser = vim.fn.shellescape(rexweb) .. " open"
            end
            require("livepreview.config").set(opts)
        end,
        keys = {
            -- always start, because a closed browser tab leaves the server up and a toggle would stop it
            { "<leader>p", "<cmd>LivePreview start<cr>", ft = "markdown", desc = "Preview markdown" },
        },
    },
}
