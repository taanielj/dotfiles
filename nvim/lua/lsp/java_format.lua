-- Finds the Java formatter a Maven project configures, for nvim to format as the project's build does. Covers
-- formatter-maven-plugin and Spotless; a project with neither gets nil.
local M = {}

---@class JavaFormat
---@field eclipse? string Eclipse formatter profile, for jdtls's java.format.settings.url
---@field cli? string conform formatter: google-java-format or palantir-java-format

---@type table<string, JavaFormat|false>
local by_root = {}

---@param path string
---@return string?
local function read(path)
    local file = io.open(path)
    if not file then
        return nil
    end
    local text = file:read("*a")
    file:close()
    return text
end

---@param bufnr integer
---@return string[] the pom.xml files from the buffer's directory up to the git root, nearest first
local function poms(bufnr)
    local git = vim.fs.root(bufnr, ".git")
    return vim.fs.find("pom.xml", {
        upward = true,
        path = vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)),
        -- find doesn't search the stop directory itself: stopping at the git root's parent keeps its pom.xml
        stop = git and vim.fs.dirname(git),
        limit = math.huge,
    })
end

---@param texts string[] pom contents, nearest first
---@return table<string, string>
local function properties(texts)
    local props = {}
    for i = #texts, 1, -1 do
        local block = texts[i]:match("<properties>(.-)</properties>")
        for name, value in (block or ""):gmatch("<([%w%._%-]+)>%s*(.-)%s*</%1>") do
            props[name] = value
        end
    end
    return props
end

---@param value string?
---@param props table<string, string>
---@return string?
local function resolve(value, props) return value and (value:gsub("%${([^}]+)}", props)) end

---@param text string
---@param artifact string
---@return string? the <plugin> block whose artifactId is artifact
local function plugin(text, artifact)
    for block in text:gmatch("<plugin>(.-)</plugin>") do
        if block:match("<artifactId>%s*" .. vim.pesc(artifact) .. "%s*</artifactId>") then
            return block
        end
    end
end

-- formatter-maven-plugin loads its configFile from the project, or from a jar its plugin dependencies put on the
-- classpath, as Debezium's debezium-ide-configs does. The jar's copy is extracted into nvim's cache for jdtls.
---@param block string
---@param dir string the pom's directory
---@param props table<string, string>
---@return string?
local function formatter_plugin_profile(block, dir, props)
    local config = resolve(block:match("<configFile>%s*(.-)%s*</configFile>"), props)
    if not config then
        return nil
    end
    local local_path = vim.fs.normalize(vim.fs.joinpath(dir, config))
    if vim.uv.fs_stat(local_path) then
        return local_path
    end
    local resource = config:gsub("^/", "")
    for dep in block:gmatch("<dependency>(.-)</dependency>") do
        local group = resolve(dep:match("<groupId>%s*(.-)%s*</groupId>"), props)
        local artifact = resolve(dep:match("<artifactId>%s*(.-)%s*</artifactId>"), props)
        local version = resolve(dep:match("<version>%s*(.-)%s*</version>"), props)
        if group and artifact and version then
            local jar = vim.fs.joinpath(
                vim.env.HOME,
                ".m2/repository",
                (group:gsub("%.", "/")),
                artifact,
                version,
                artifact .. "-" .. version .. ".jar"
            )
            local cached = vim.fs.joinpath(
                vim.fn.stdpath("cache"),
                "java-format",
                artifact .. "-" .. version .. "-" .. vim.fs.basename(resource)
            )
            if vim.uv.fs_stat(cached) then
                return cached
            end
            if vim.uv.fs_stat(jar) then
                local extracted = vim.system({ "unzip", "-p", jar, resource }):wait()
                if extracted.code == 0 and extracted.stdout ~= "" then
                    vim.fn.mkdir(vim.fs.dirname(cached), "p")
                    local file = assert(io.open(cached, "w"))
                    file:write(extracted.stdout)
                    file:close()
                    return cached
                end
            end
        end
    end
end

---@param block string
---@param dir string the pom's directory
---@param props table<string, string>
---@return JavaFormat?
local function spotless(block, dir, props)
    local java = block:match("<java>(.-)</java>")
    if not java then
        return nil
    end
    if java:match("<palantirJavaFormat") then
        return { cli = "palantir-java-format" }
    end
    if java:match("<googleJavaFormat") then
        return { cli = "google-java-format" }
    end
    local file = resolve((java:match("<eclipse>(.-)</eclipse>") or ""):match("<file>%s*(.-)%s*</file>"), props)
    if file then
        return { eclipse = vim.fs.normalize(vim.fs.joinpath(dir, file)) }
    end
end

---@param bufnr integer
---@return JavaFormat?
function M.resolve(bufnr)
    local files = poms(bufnr)
    if #files == 0 then
        return nil
    end
    local root = vim.fs.dirname(files[#files])
    if by_root[root] ~= nil then
        return by_root[root] or nil
    end
    local texts = vim.tbl_map(read, files)
    local props = properties(texts)
    local found
    for i, text in ipairs(texts) do
        local dir = vim.fs.dirname(files[i])
        local formatter = plugin(text, "formatter-maven-plugin")
        local profile = formatter and formatter_plugin_profile(formatter, dir, props)
        found = profile and { eclipse = profile }
        if not found then
            local block = plugin(text, "spotless-maven-plugin")
            found = block and spotless(block, dir, props)
        end
        if found then
            break
        end
    end
    by_root[root] = found or false
    return found
end

return M
