local CACHE_DIR = (os.getenv("HOME") or "") .. "/.cache/thinker-scripts/wallpaper/"

-- Notification helpers
local function fail(ctx, msg)
    Thinker.notif.err(("wallpaper.%s: %s"):format(ctx, msg))
end

local function warn(ctx, msg)
    Thinker.notif.wrn(("wallpaper.%s: %s"):format(ctx, msg))
end

-- Utilities
local function ensure_cache()
    os.execute("mkdir -p " .. CACHE_DIR)
end

local function shell_quote(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function hash(str)
    local p = io.popen("printf '%s' " .. shell_quote(str) .. " | md5sum | cut -d' ' -f1")
    local h = p:read("*a"):gsub("\n", "")
    p:close()
    return h
end

local function is_dir(path)
    local p = io.popen("test -d " .. shell_quote(path) .. " && echo 1 || echo 0")
    local r = p:read("*a"):gsub("%s", "")
    p:close()
    return r == "1"
end

local function read_index(path)
    local f = io.open(path, "r")
    if not f then return -1 end
    local content = f:read("*a")
    f:close()
    local n = tonumber(content)
    return (n and n >= 0) and n or -1
end

local function write_index(path, idx)
    ensure_cache()
    local f = io.open(path, "w")
    if f then
        f:write(tostring(idx))
        f:close()
    end
end

local function count_lines(s)
    local n = 0
    for _ in s:gmatch("[^\n]+") do n = n + 1 end
    return n
end

local function item_by_idx(list, idx)
    local i = 0
    for line in list:gmatch("[^\n]+") do
        if i == idx then return line end
        i = i + 1
    end
    return nil
end

-- FS scan
local function scan_dirs(parent)
    local cmd = string.format(
        "find %s -maxdepth 1 -mindepth 1 -type d -not -name '.*' -prune -printf '%%p\\n' | sort -V",
        shell_quote(parent)
    )
    local p = io.popen(cmd)
    local out = p:read("*a")
    p:close()
    return out
end

local function scan_files(dir)
    local cmd = string.format(
        "find %s -maxdepth 1 -type f \\( " ..
        "-iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o " ..
        "-iname '*.bmp' -o -iname '*.gif' -o -iname '*.tiff' -o -iname '*.webp' " ..
        "\\) -printf '%%p\\n' | sort -V",
        shell_quote(dir)
    )
    local p = io.popen(cmd)
    local out = p:read("*a")
    p:close()
    return out
end

-- Cache paths
local function file_list_path(dir)    return CACHE_DIR .. "file_list_" .. hash(dir)    end
local function dir_index_path(parent) return CACHE_DIR .. "dir_index_" .. hash(parent) end
local function file_index_path(dir)   return CACHE_DIR .. "img_index_" .. hash(dir)    end

-- Index helpers
local function get_dir_index(parent)    return read_index(dir_index_path(parent)) end
local function set_dir_index(parent, i) write_index(dir_index_path(parent), i)     end
local function get_file_index(dir)      return read_index(file_index_path(dir))   end
local function set_file_index(dir, i)   write_index(file_index_path(dir), i)      end

-- Working dir
local function set_working_dir(dir)
    ensure_cache()
    local f = io.open(CACHE_DIR .. "current_working_dir", "w")
    if f then
        f:write(dir)
        f:close()
    end
end

local function get_working_dir()
    local f = io.open(CACHE_DIR .. "current_working_dir", "r")
    if not f then return nil end
    local dir = f:read("*a"):gsub("\n", "")
    f:close()
    return dir
end

-- swaybg
local function set_wallpaper(file, color)
    if color ~= nil then
        local cmd = string.format(
            "pkill -x swaybg 2>/dev/null; sleep 0.1; setsid swaybg -m fill -c %s >/dev/null 2>&1",
            shell_quote(Thinker.color.background_normal))
        hl.exec_cmd(cmd)
        return
    end

    local cmd = string.format(
        "pkill -x swaybg 2>/dev/null; sleep 0.1; setsid swaybg -i %s -m fill -c 2c2a24 >/dev/null 2>&1 ",
        shell_quote(file))
    hl.exec_cmd(cmd)
end

local function check_swaybg(ctx)
    if not os.getenv("WAYLAND_DISPLAY") then
        fail(ctx, "WAYLAND_DISPLAY is not set")
    end
end

-- Sync
local function sync_dir(ctx, dir)
    if not is_dir(dir) then
        fail(ctx, "Directory not found: " .. dir)
    end
    local list = scan_files(dir)
    ensure_cache()
    local f = io.open(file_list_path(dir), "w")
    if f then
        f:write(list)
        f:close()
    end
    return count_lines(list)
end

local function get_cached_file_list(ctx, dir)
    local path = file_list_path(dir)
    local f = io.open(path, "r")
    if not f then
        warn(ctx, "No cache for " .. dir ..
            "; auto-syncing (next time call 'wallpaper.sync(\"" .. dir .. "\")' before swap)")
        sync_dir(ctx, dir)
        f = io.open(path, "r")
        if not f then
            fail(ctx, "Unable to create cache for " .. dir)
        end
    end
    local content = f:read("*a")
    f:close()
    return content
end

-- Shared validation helpers
local function require_dir(ctx, dir)
    if not dir then
        fail(ctx, "Directory argument is required")
    end
    if not is_dir(dir) then
        fail(ctx, "Directory not found: " .. dir)
    end
    return dir
end

local function get_working_dir_or_fail(ctx)
    local dir = get_working_dir()
    if not dir then
        fail(ctx, "Working directory not set; use wdirnext first")
    end
    if not is_dir(dir) then
        fail(ctx, "Working directory no longer exists: " .. dir)
    end
    return dir
end

local function get_list_or_fail(ctx, dir)
    local list = get_cached_file_list(ctx, dir)
    local total = count_lines(list)
    if total == 0 then
        fail(ctx, "No images in directory: " .. dir)
    end
    return list, total
end

local function get_file_or_fail(ctx, list, idx)
    local file = item_by_idx(list, idx)
    if not file then
        fail(ctx, "Unable to get file at index " .. tostring(idx))
    end
    return file
end

-- Core operations

local function step_wallpaper(ctx, dir, mode)
    local list, total = get_list_or_fail(ctx, dir)
    local idx = get_file_index(dir)
    local new_idx
    if mode == "next" then
        new_idx = (idx + 1 + total) % total
    elseif mode == "prev" then
        new_idx = (idx - 1 + total) % total
    elseif mode == "random" then
        new_idx = math.random(total) - 1
    elseif mode == "load" then
        if idx < 0 or idx >= total then
            idx = 0
        end
        new_idx = idx
    else
        error("unknown step mode: " .. tostring(mode))
    end

    local file = get_file_or_fail(ctx, list, new_idx)
    check_swaybg(ctx)
    set_wallpaper(file)
    if mode ~= "load" then
        set_file_index(dir, new_idx)
    end
end

local function swap_wdir(ctx, parent, direction)
    if not is_dir(parent) then
        fail(ctx, "Directory not found: " .. parent)
    end
    local list = scan_dirs(parent)
    local total = count_lines(list)
    if total == 0 then
        fail(ctx, "No subdirectories in " .. parent)
    end
    local current = get_dir_index(parent)
    local new_idx = (current + direction + total) % total
    local selected = item_by_idx(list, new_idx)
    if not selected then
        fail(ctx, "Unable to get directory at index " .. tostring(new_idx))
    end
    set_working_dir(selected)
    set_dir_index(parent, new_idx)
    Thinker.notif.inf("Working dir: " .. selected)
    return selected
end

-- Public API

function Thinker.wallpaper.sync(dir)
    if not dir then
        dir = get_working_dir()
        if not dir then
            fail("sync", "Working directory not set; pass an explicit path: wallpaper.sync(\"/path\")")
        end
    end
    local n = sync_dir("sync", dir)
    Thinker.notif.inf(string.format("Synchronized: %s (%d files)", dir, n))
end

function Thinker.wallpaper.destroy()
    os.execute("rm -rf " .. CACHE_DIR)
    Thinker.notif.inf("Cache removed: " .. CACHE_DIR)
end

function Thinker.wallpaper.wdirnext(parent)
    local selected = swap_wdir("wdirnext", parent, -1)
    sync_dir("wdirnext", selected)
    step_wallpaper("wdirnext", selected, "load")
end

function Thinker.wallpaper.wdirprev(parent)
    local selected = swap_wdir("wdirprev", parent, 1)
    sync_dir("wdirprev", selected)
    step_wallpaper("wdirprev", selected, "load")
end

function Thinker.wallpaper.next(dir)
    require_dir("next", dir)
    step_wallpaper("next", dir, "next")
end

function Thinker.wallpaper.prev(dir)
    require_dir("prev", dir)
    step_wallpaper("prev", dir, "prev")
end

function Thinker.wallpaper.random(dir)
    require_dir("random", dir)
    step_wallpaper("random", dir, "random")
end

function Thinker.wallpaper.load(dir)
    require_dir("load", dir)
    step_wallpaper("load", dir, "load")
end

function Thinker.wallpaper.wnext()
    step_wallpaper("wnext", get_working_dir_or_fail("wnext"), "next")
end

function Thinker.wallpaper.wprev()
    step_wallpaper("wprev", get_working_dir_or_fail("wprev"), "prev")
end

function Thinker.wallpaper.wrandom()
    step_wallpaper("wrandom", get_working_dir_or_fail("wrandom"), "random")
end

function Thinker.wallpaper.wload()
    step_wallpaper("wload", get_working_dir_or_fail("wload"), "load")
end

function Thinker.wallpaper.default()
    check_swaybg("default")
    set_wallpaper(nil, Thinker.color.background_dark)
end
