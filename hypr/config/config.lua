Thinker = {}
Thinker.uwsm_cmd = "uwsm app --"
Thinker.mic_status = false

Thinker.wallpaper = {}
Thinker.wallpaper.script = "~/.config/hypr/scripts/wallpaper_switch.sh"
Thinker.wallpaper.dir = os.getenv("HOME") .. "/wallpaper/"

Thinker.apps = {}
Thinker.apps.terminal = "alacritty"
Thinker.apps.browser = "firefox"
Thinker.apps.filer = Thinker.apps.terminal .. " -e spf"
Thinker.apps.messenger = "/bin/Telegram"

Thinker.workspace = {}
Thinker.workspace.count = 10
Thinker.workspace.current_layout_index = 1

Thinker.notif = {}
Thinker.notif.font_size = 18
Thinker.notif.timeout_sec = 3

Thinker.display = {}
-- Add monitors in the order in which you want to map workspaces to them
-- (for example, the first workspace will be assigned to the first monitor
-- when calling 'workspace.rebuild()', the second to the second monitor, and so on).
Thinker.display.list = {
    -- first workspace
    {
        output = "eDP-1",
        mode = "1920x1200@60",
        position = "0x0",
        scale = 1.25
    },
    -- second workspace1920x1080
    {
        output = "HDMI-A-1",
        mode = "1920x1080@60",
        position = "1536x-800",
        scale = 1
    },
    -- third workspace
    -- {
    --     output = "DP-1",
    --     mode = "1920x1080@60",
    --     position = "auto-up",
    --     scale = 1.5
    -- }
}
Thinker.display.current_monitor_pos = 1
