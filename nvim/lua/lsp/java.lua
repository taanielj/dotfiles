-- sonarlint.nvim pairs its client with jdtls only when both have the same root_dir.
local M = {}

M.root_markers = { "mvnw", "pom.xml", "gradlew", "build.gradle", ".git" }

---@param bufnr integer
---@return string?
function M.root(bufnr) return vim.fs.root(bufnr, M.root_markers) end

return M
