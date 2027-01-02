-- =============================================================================
-- Hyprland Main Configuration (Lua API, Hyprland 0.55+/0.57+)
-- Arch Linux / Arch OLED + Subtle Anime
-- =============================================================================

local home = os.getenv("HOME") or ""
local config_home = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local cache_home = os.getenv("XDG_CACHE_HOME") or (home .. "/.cache")
local akit4_cache = cache_home .. "/akit4-dotfiles"
local scripts = home .. "/.local/bin"

local function load_optional_table(path)
    local ok, res = pcall(dofile, path)
    if ok and type(res) == "table" then
        return res
    end
    return nil
end

local function load_optional_chunk(path)
    local ok = pcall(dofile, path)
    return ok
end

-- =============================================================================
-- Theme (sakura OLED defaults + live override from theme-apply.sh)
-- =============================================================================

local theme = {
    bg = "rgb(000000)",
    surface = "rgb(050507)",
    ink = "rgb(f2eef0)",
    ink_muted = "rgb(9c8f96)",
    accent = "rgb(f03a65)",
    accent_soft = "rgb(ff9eb5)",
    border_active = "rgb(f03a65)",
    border_inactive = "rgb(1c171b)",
    danger = "rgb(fb7185)",
}

local live_theme = load_optional_table(akit4_cache .. "/theme-hypr.lua")
if live_theme then
    for k, v in pairs(live_theme) do
        if type(v) == "string" then
            theme[k] = v
        end
    end
end

-- =============================================================================
-- Environment Variables (NVIDIA Wayland + Qt/GTK/Electron)
-- =============================================================================

hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("NVD_BACKEND", "direct")
hl.env("__GL_GSYNC_ALLOWED", "0")
hl.env("__GL_VRR_ALLOWED", "0")

hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_ENABLE_HIGHDPI_SCALING", "1")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("GTK_THEME", "Adwaita:dark")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("STEAM_FORCE_DESKTOPUI_SCALING", "1.5")

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("EDITOR", "nano")
hl.env("VISUAL", "nano")

-- =============================================================================
-- Monitors (safe fallback + dynamic 3-monitor layout from monitor-detect.sh)
-- =============================================================================

hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})

load_optional_chunk(akit4_cache .. "/monitors-auto.lua")

-- =============================================================================
-- Core Options, Input, Decoration, XWayland & OLED Look
-- =============================================================================

hl.config({
    general = {
        gaps_in = 6,
        gaps_out = 12,
        border_size = 2,
        col = {
            active_border = theme.border_active,
            inactive_border = theme.border_inactive,
        },
        resize_on_border = true,
        extend_border_grab_area = 12,
        allow_tearing = false,
        layout = "dwindle",
    },

    dwindle = {
        preserve_split = true,
        smart_split = false,
        smart_resizing = true,
        force_split = 2,
        split_width_multiplier = 0.25,
    },

    input = {
        kb_layout = "es",
        kb_variant = "",
        kb_model = "",
        kb_options = "",
        kb_rules = "",

        numlock_by_default = true,
        repeat_rate = 35,
        repeat_delay = 240,

        follow_mouse = 2,
        mouse_refocus = false,
        sensitivity = 0.0,
        accel_profile = "flat",

        touchpad = {
            natural_scroll = true,
        },
    },

    decoration = {
        rounding = 10,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        fullscreen_opacity = 1.0,
        dim_inactive = false,

        blur = {
            enabled = true,
            size = 6,
            passes = 3,
            new_optimizations = true,
            ignore_opacity = true,
            xray = false,
            noise = 0.012,
            contrast = 1.08,
            brightness = 0.92,
            vibrancy = 0.16,
        },

        shadow = {
            enabled = true,
            range = 20,
            render_power = 3,
            color = "rgba(000000dd)",
            color_inactive = "rgba(00000066)",
        },
    },

    animations = {
        enabled = true,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        background_color = theme.bg,
        vrr = 0,
        focus_on_activate = true,
        mouse_move_enables_dpms = true,
        key_press_enables_dpms = true,
    },

    render = {
        direct_scanout = 0,
        cm_auto_hdr = 0,
        cm_enabled = false,
        not_shown_fifo_lock = 2,
    },

    cursor = {
        no_hardware_cursors = true,
        inactive_timeout = 5,
    },

    xwayland = {
        force_zero_scaling = true,
    },

    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
})

-- =============================================================================
-- 120 Hz Crisp Animations
-- =============================================================================

hl.curve("outExpo",   { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })
hl.curve("outCubic",  { type = "bezier", points = { { 0.33, 1.0 }, { 0.68, 1.0 } } })
hl.curve("easeInOut", { type = "bezier", points = { { 0.42, 0.0 }, { 0.58, 1.0 } } })
hl.curve("linear",    { type = "bezier", points = { { 0.0, 0.0 },  { 1.0, 1.0 } } })

hl.animation({ leaf = "windows",          enabled = true,  speed = 3.2, bezier = "outExpo",  style = "popin 88%" })
hl.animation({ leaf = "windowsIn",        enabled = true,  speed = 3.0, bezier = "outExpo",  style = "popin 88%" })
hl.animation({ leaf = "windowsOut",       enabled = true,  speed = 2.4, bezier = "outCubic", style = "popin 90%" })
hl.animation({ leaf = "windowsMove",      enabled = true,  speed = 3.0, bezier = "outExpo" })

hl.animation({ leaf = "border",           enabled = true,  speed = 4.0, bezier = "outCubic" })
hl.animation({ leaf = "borderangle",      enabled = false })

hl.animation({ leaf = "fade",             enabled = true,  speed = 2.5, bezier = "outCubic" })
hl.animation({ leaf = "fadeIn",           enabled = true,  speed = 2.5, bezier = "outCubic" })
hl.animation({ leaf = "fadeOut",          enabled = true,  speed = 2.0, bezier = "outCubic" })
hl.animation({ leaf = "fadeDim",          enabled = true,  speed = 2.5, bezier = "outCubic" })

hl.animation({ leaf = "workspaces",       enabled = true,  speed = 3.0, bezier = "outExpo",  style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true,  speed = 3.0, bezier = "outExpo",  style = "slidevert" })

hl.animation({ leaf = "layers",           enabled = true,  speed = 2.6, bezier = "outExpo",  style = "fade" })
hl.animation({ leaf = "layersIn",         enabled = true,  speed = 2.6, bezier = "outExpo",  style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true,  speed = 2.0, bezier = "outCubic", style = "fade" })

-- =============================================================================
-- Window Rules
-- =============================================================================

local function read_primary_monitor()
    local f = io.open(akit4_cache .. "/primary-monitor", "r")
    if f then
        local m = f:read("*l")
        f:close()
        if m and m ~= "" then
            return m
        end
    end
    return nil
end

local primary_mon = read_primary_monitor()

hl.window_rule({
    name = "pavucontrol-popup",
    match = { class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol)$" },
    float = true,
    size = "860 560",
    monitor = primary_mon,
    center = true,
})

hl.window_rule({
    name = "system-dialogs",
    match = { class = "^(blueman-manager|nm-connection-editor|org\\.kde\\.polkit-kde-authentication-agent-1)$" },
    float = true,
    size = "860 560",
    monitor = primary_mon,
    center = true,
})

hl.window_rule({
    name = "drag-and-drop-pill",
    match = { class = "^(ripdrag|dragon-drop|it\\.catboy\\.ripdrag)$" },
    float = true,
    size = "360 220",
    center = true,
})

hl.window_rule({
    name = "file-dialogs",
    match = { title = "^(Open File|Open Files|Open Image|Choose File|Choose Files|Choose a File|Select File|Select a File|Select Files|Save File|Save As|Save Image|Save Page|Enter name of file|Select Folder|File Upload|Confirm|Export|Abrir archivo|Abrir archivos|Abrir imagen|Guardar archivo|Guardar como|Guardar imagen|Guardar página|Seleccionar archivo|Seleccionar carpeta).*$" },
    float = true,
    size = "960 640",
    monitor = primary_mon,
    center = true,
    no_blur = true,
})

hl.window_rule({
    name = "portal-gtk-dialogs",
    match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-gnome|org\\.freedesktop\\.impl\\.portal\\.desktop\\.(gtk|gnome)|zenity|kdialog)$" },
    float = true,
    size = "1020 680",
    monitor = primary_mon,
    center = true,
    no_blur = true,
})

hl.window_rule({
    name = "picture-in-picture",
    match = { title = "^(Picture-in-Picture|Imagen en imagen)$" },
    float = true,
    pin = true,
    keep_aspect_ratio = true,
    size = "480 270",
    move = "monitor_w-500 monitor_h-290",
})

hl.window_rule({
    name = "idle-inhibit-fullscreen",
    match = { class = ".*" },
    idle_inhibit = "fullscreen",
})

hl.window_rule({
    name = "steam-notifications",
    match = { class = "^(steam)$", title = "^(notificationtoasts_.*_desktop)$" },
    float = true,
    no_initial_focus = true,
    pin = true,
    move = "monitor_w-window_w-16 monitor_h-window_h-16",
})

hl.window_rule({
    name = "steam-login",
    match = { class = "^(steam)$", title = "^(Sign in to Steam|Iniciar sesión en Steam)$" },
    float = true,
    size = "780 560",
    monitor = primary_mon,
    center = true,
})

hl.window_rule({
    name = "steam-popups",
    match = { class = "^(steam)$", title = "^(Friends List|Steam Settings|Lista de amigos|Parámetros de Steam|Updating Steam.*|Steam - .*)$" },
    float = true,
    monitor = primary_mon,
    center = true,
})

hl.window_rule({
    name = "games-tearing",
    match = { class = "^(steam_app_.*|gamescope|cs2|dota2)$" },
    immediate = true,
})

hl.window_rule({
    name = "games-fullscreen",
    match = { class = "^(steam_app_.*|gamescope)$" },
    fullscreen = true,
    no_blur = true,
    no_shadow = true,
})

hl.window_rule({
    name = "opaque-fullscreen",
    match = { fullscreen = true },
    opaque = true,
})

hl.window_rule({
    name = "opaque-media",
    match = { class = "^(mpv|vlc|firefox)$" },
    opaque = true,
})

-- =============================================================================
-- Keybinds (Debian GNOME Ergonomics + Hyprland Multi-Monitor)
-- Note: Hyprland 0.57.2 Lua hl.dsp.exec_cmd() is a no-op; use hl.exec_cmd()
-- inside a Lua callback so every command bind executes reliably.
-- =============================================================================

local function run(cmd)
    return function()
        hl.exec_cmd(cmd)
    end
end

local function dsp(d)
    return function()
        hl.dispatch(d)
    end
end

local rofi_primary = "sh -c 'if pkill -x rofi 2>/dev/null; then exit 0; fi; mon=$(cat \"" .. akit4_cache .. "/primary-monitor\" 2>/dev/null || echo DP-1); exec rofi -m \"${mon:-DP-1}\" -show drun -show-icons'"

-- Applications & System
hl.bind("CTRL + ALT + t",    run("kitty"))
hl.bind("SUPER + Return",    run("kitty"))
hl.bind("SUPER + Super_L",   run(rofi_primary), { release = true })
hl.bind("ALT + F2",          run(rofi_primary))
hl.bind("SUPER + e",         run("kitty -e yazi"))
hl.bind("SUPER + SHIFT + e", run("thunar"))
hl.bind("SUPER + v",         run("qs ipc call clipboard toggle"))
hl.bind("SUPER + l",         run("hyprlock"))

-- Native 120 Hz Windows-Style Alt+Tab / Super+Tab (Quickshell IPC: hold Alt, tap Tab cyclically including current window, release Alt to switch)
hl.bind("ALT + Tab",           run("qs ipc call alttab next"))
hl.bind("ALT + SHIFT + Tab",   run("qs ipc call alttab prev"))
hl.bind("ALT + Alt_L",         run("qs ipc call alttab accept"), { release = true, transparent = true })
hl.bind("Alt_L",               run("qs ipc call alttab accept"), { release = true, transparent = true })
hl.bind("ALT + Alt_R",         run("qs ipc call alttab accept"), { release = true, transparent = true })
hl.bind("Alt_R",               run("qs ipc call alttab accept"), { release = true, transparent = true })
hl.bind("ALT + Escape",        run("qs ipc call alttab cancel"))
hl.bind("SUPER + Tab",         run("qs ipc call alttab next"))
hl.bind("SUPER + SHIFT + Tab", run("qs ipc call alttab prev"))

-- Firefox tabs: Firefox en Linux usa Alt+1..9 por defecto; exponer Ctrl+1..9
-- Ctrl+1..9 cambia de pestaña en Firefox sin robar el atajo al resto de apps.
local function active_is_firefox()
    local win = hl.get_active_window()
    if not win then
        return false
    end
    local class = string.lower(tostring(win.class or win.initial_class or ""))
    return class:find("firefox", 1, true) ~= nil
end

local function send_shortcut(mods, key)
    hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key }))
end

for i = 1, 9 do
    local key = tostring(i)
    hl.bind("CTRL + " .. key, function()
        if active_is_firefox() then
            send_shortcut("ALT", key)
        end
    end, { non_consuming = true })
    hl.bind("ALT + " .. key, function()
        if not active_is_firefox() then
            send_shortcut("ALT", key)
        end
    end)
end

-- Mado Hub (Resumen) & Clanker IA Local & Shortcuts Cheatsheet (Quickshell IPC)
hl.bind("SUPER + space",     run("sh -c 'qs ipc call mado toggle >/dev/null 2>&1 || quickshell ipc call mado toggle >/dev/null 2>&1 || true'"))
hl.bind("SUPER + SHIFT + i", run(scripts .. "/clanker-toggle.sh"))
hl.bind("ALT + q",           run(scripts .. "/clanker-toggle.sh"))
hl.bind("SUPER + F1",        run("sh -c 'qs ipc call shortcuts toggle >/dev/null 2>&1 || quickshell ipc call shortcuts toggle >/dev/null 2>&1 || true'"))

-- Window Management
hl.bind("CTRL + q",              dsp(hl.dsp.window.close()))
hl.bind("ALT + F4",              dsp(hl.dsp.window.close()))
hl.bind("SUPER + q",             dsp(hl.dsp.window.close()))
hl.bind("ALT + F10",             dsp(hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })))
hl.bind("SUPER + f",             dsp(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })))
hl.bind("SUPER + SHIFT + space", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    hl.dispatch(hl.dsp.window.center())
end)
hl.bind("SUPER + t",             dsp(hl.dsp.layout("togglesplit")))

-- Resize Active Window (Super + Arrows, 80px steps; avoid repeating=true bug on 0.57.2 Lua callbacks)
hl.bind("SUPER + Left",  dsp(hl.dsp.window.resize({ x = -80, y = 0,   relative = true })))
hl.bind("SUPER + Right", dsp(hl.dsp.window.resize({ x = 80,  y = 0,   relative = true })))
hl.bind("SUPER + Up",    dsp(hl.dsp.window.resize({ x = 0,   y = -80, relative = true })))
hl.bind("SUPER + Down",  dsp(hl.dsp.window.resize({ x = 0,   y = 80,  relative = true })))

-- Focus Windows (Super + HJKL)
hl.bind("SUPER + h",     dsp(hl.dsp.focus({ direction = "left" })))
hl.bind("SUPER + j",     dsp(hl.dsp.focus({ direction = "down" })))
hl.bind("SUPER + k",     dsp(hl.dsp.focus({ direction = "up" })))

-- Move / Swap Window (Mado style: Alt + Shift + Arrows; swap -> togglesplit -> cross-monitor move)
hl.bind("ALT + SHIFT + Left",  run(scripts .. "/window-move-local.sh left"))
hl.bind("ALT + SHIFT + Right", run(scripts .. "/window-move-local.sh right"))
hl.bind("ALT + SHIFT + Up",    run(scripts .. "/window-move-local.sh up"))
hl.bind("ALT + SHIFT + Down",  run(scripts .. "/window-move-local.sh down"))

-- Direct Monitor Jump & Send (code:10/11/12 = physical keys 1/2/3, immune to Spanish Shift symbols)
-- 1 = Left LG, 2 = Center ASUS 4K, 3 = Right AOC
local monitor_keycodes = { "code:10", "code:11", "code:12" }
for m, kc in ipairs(monitor_keycodes) do
    hl.bind("SUPER + " .. kc,       run(scripts .. "/monitor-focus.sh focus " .. m))
    hl.bind("ALT + SHIFT + " .. kc, run(scripts .. "/monitor-focus.sh move " .. m))
end

-- Workspaces (GNOME primary-display workspaces 1-4: stays on current monitor, never leaks to side displays L/R)
hl.bind("SUPER + ALT + Left",          dsp(hl.dsp.focus({ workspace = "m-1" })))
hl.bind("SUPER + ALT + Right",         dsp(hl.dsp.focus({ workspace = "m+1" })))
hl.bind("SUPER + ALT + SHIFT + Left",  dsp(hl.dsp.window.move({ workspace = "m-1" })))
hl.bind("SUPER + ALT + SHIFT + Right", dsp(hl.dsp.window.move({ workspace = "m+1" })))
hl.bind("SUPER + Page_Up",             dsp(hl.dsp.focus({ workspace = "m-1" })))
hl.bind("SUPER + Page_Down",           dsp(hl.dsp.focus({ workspace = "m+1" })))
hl.bind("SUPER + SHIFT + Page_Up",     dsp(hl.dsp.window.move({ workspace = "m-1" })))
hl.bind("SUPER + SHIFT + Page_Down",   dsp(hl.dsp.window.move({ workspace = "m+1" })))

-- Screenshots & Screen Recording Clips (Print / Super+Shift+S = photo, Super+Shift+R = area clip, Super+Alt+R = full clip)
hl.bind("Print",             run(scripts .. "/screenshot.sh area"))
hl.bind("SUPER + SHIFT + s", run(scripts .. "/screenshot.sh area"))
hl.bind("SHIFT + Print",     run(scripts .. "/screenshot.sh full"))
hl.bind("SUPER + SHIFT + r", run(scripts .. "/screen-record.sh area"))
hl.bind("SUPER + ALT + r",   run(scripts .. "/screen-record.sh full"))

-- Theme, Wallpaper & Audio Output
hl.bind("SUPER + SHIFT + t", run(scripts .. "/theme-apply.sh next"))
hl.bind("SUPER + SHIFT + w", run(scripts .. "/wallpaper-next.sh"))
hl.bind("SUPER + SHIFT + a", run(scripts .. "/audio-cycle.sh"))

-- Media & Volume Keys
hl.bind("XF86AudioRaiseVolume", run("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        { locked = true, repeating = true })
hl.bind("XF86AudioMute",        run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       { locked = true })
hl.bind("XF86AudioPlay",        run(scripts .. "/mado-media.sh play-pause"),              { locked = true })
hl.bind("XF86AudioNext",        run(scripts .. "/mado-media.sh next"),                    { locked = true })
hl.bind("XF86AudioPrev",        run(scripts .. "/mado-media.sh previous"),                { locked = true })

-- Mouse Move / Resize (GNOME standard: Super + Drag)
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- =============================================================================
-- Autostart
-- =============================================================================

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("sh -c 'command -v xrdb >/dev/null 2>&1 && [ -f \"$HOME/.Xresources\" ] && xrdb -merge \"$HOME/.Xresources\" || true'")
    hl.exec_cmd("sh -c 'command -v xsettingsd >/dev/null 2>&1 && exec xsettingsd || true'")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd(scripts .. "/monitor-detect.sh")
    hl.exec_cmd("sh -c 'command -v awww-daemon >/dev/null 2>&1 && exec awww-daemon || (command -v swww-daemon >/dev/null 2>&1 && exec swww-daemon)'")
    hl.exec_cmd("mako")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd(scripts .. "/theme-apply.sh restore")
    hl.exec_cmd("sh -c 'command -v quickshell >/dev/null 2>&1 && exec quickshell -c " .. config_home .. "/quickshell || exec qs -c " .. config_home .. "/quickshell'")
end)
