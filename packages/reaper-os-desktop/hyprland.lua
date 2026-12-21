-- Reaper OS: the Hyprland session (Hyprland 0.57 and later read Lua only).
-- To change it, make ~/.config/reaper-os/hyprland.lua; reaper-session uses
-- that one if it exists. It can start with
--     require("/usr/share/reaper-os/hypr/hyprland")
-- and add to this, or replace it entirely.
-- Moodboard palette: ink #131217, slate #2f3641, taupe #87776d, cream #ebcfb1, ochre #bd8e59, rust #c7582e

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.env("XCURSOR_THEME", "Reaper")
hl.env("XCURSOR_SIZE", "24")
-- Qt apps on Wayland, and on X for the few that ship without Wayland support,
-- instead of not starting at all.
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
-- Qt apps leave the window's frame to Hyprland instead of drawing a second
-- title bar of their own.
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
-- Electron apps (VS Code, Discord, Obsidian, Slack) run on Wayland, so their
-- text is sharp at 125% and 150% instead of blurry.
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
-- Java apps (IntelliJ, Android Studio, the Minecraft launcher) open grey and
-- empty under a tiling compositor without this.
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")

hl.on("hyprland.start", function()
    -- DISPLAY too, so the file picker can attach to apps that run through X
    -- (otherwise picking a file in them silently does nothing).
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE XDG_CONFIG_DIRS QT_QPA_PLATFORM QT_WAYLAND_DISABLE_WINDOWDECORATION ELECTRON_OZONE_PLATFORM_HINT _JAVA_AWT_WM_NONREPARENTING SSH_AUTH_SOCK")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE XDG_CONFIG_DIRS QT_QPA_PLATFORM QT_WAYLAND_DISABLE_WINDOWDECORATION ELECTRON_OZONE_PLATFORM_HINT _JAVA_AWT_WM_NONREPARENTING SSH_AUTH_SOCK")
    -- Living wallpaper, the bar and the login slash, first of all because
    -- they're what you see; falls back to a still image if it can't run.
    hl.exec_cmd("reaper-desktop")
    -- The admin password prompt: the shell's own when it registers with Polkit
    -- (it leaves $XDG_RUNTIME_DIR/reaper-polkit), hyprpolkitagent otherwise.
    hl.exec_cmd("sh -c 'f=\"$XDG_RUNTIME_DIR/reaper-polkit\"; rm -f \"$f\"; sleep 12; [ -e \"$f\" ] || exec systemctl --user start hyprpolkitagent.service'")
    -- Apps set to start when you sign in (Discord, Steam, a sync client:
    -- ~/.config/autostart and /etc/xdg/autostart) start, through systemd's
    -- autostart target, once they can see the session; ones meant only for
    -- another desktop are left out by their OnlyShowIn and NotShowIn.
    hl.exec_cmd("sh -c 'systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_CONFIG_DIRS; exec systemctl --user start xdg-desktop-autostart.target'")
    hl.exec_cmd("systemctl --user start deathreaper-reaperd.service")
    -- Once a day, looks for a newer Reaper OS and tells you (reaper-update --notify).
    hl.exec_cmd("systemctl --user start reaper-update-check.timer")
    -- Every few hours, says so if the disk is nearly full (reaper-disk --notify).
    hl.exec_cmd("systemctl --user start reaper-disk-check.timer")
    -- A Bluetooth headset's own play, pause and skip buttons reach the music
    -- player (bluez's mpris-proxy); without it they do nothing.
    hl.exec_cmd("systemctl --user start mpris-proxy.service")
    hl.exec_cmd("reaper-overlay")
    hl.exec_cmd("reaper-idle")
    -- GTK and Qt apps in the graveyard palette, the first time only (Settings > Look turns it off).
    hl.exec_cmd("reaper-apptheme init")
    -- Typing in other languages and the screen reader, when they are installed.
    hl.exec_cmd("reaper-assist")
    -- Your phone through KDE Connect, when the Phone choice installed it.
    hl.exec_cmd("reaper-phone start")
    -- Booted a snapshot from the boot menu? Ask once whether to keep it.
    hl.exec_cmd("reaper-snapshot-prompt")
    -- Something an old rice left behind that breaks this one? One notice
    -- (once the notices are up), and >clean in the launcher clears it.
    hl.exec_cmd("sh -c 'sleep 20; exec reaper-clean --notify'")
    hl.exec_cmd("sh -c 'sleep 2; exec reaper-lid sync'")
    -- A 2-in-1 laptop's screen turns as you turn it (leaves at once without
    -- an accelerometer).
    hl.exec_cmd("reaper-rotate")
    -- Thunar waits in the background (where Everyday installed it), so its
    -- windows open at once and a USB drive plugged in is mounted and opened.
    hl.exec_cmd("sh -c 'command -v thunar >/dev/null && exec thunar --daemon'")
    -- A battery limit set in Settings > Power, put back where the laptop
    -- forgot it at boot.
    hl.exec_cmd("sh -c '[ -s /etc/reaper-os/battery-limit ] && exec pkexec /usr/lib/reaper-os/reaper-battery-limit restore'")
end)

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 12,
        border_size = 2,
        col = {
            active_border = { colors = { "rgba(c7582eff)", "rgba(bd8e59ff)" }, angle = 45 },
            inactive_border = "rgba(2f3641ff)",
        },
        layout = "dwindle",
        -- Off until Settings > Access asks for the lowest latency in games:
        -- then game mode lets just the game's window tear.
        allow_tearing = false,
    },
    decoration = {
        rounding = 0,            -- square corners to match the pixel art
        active_opacity = 1.0,
        inactive_opacity = 0.94,
        shadow = { enabled = false },
        blur = {
            enabled = true,
            size = 4,
            passes = 1,          -- one pass: cheap on the GPU, still softens what's behind
        },
    },
    animations = { enabled = true },
    misc = {
        background_color = 0xff131217,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        -- If the shell's lock screen ever dies while locked, reaper-lock (from a
        -- TTY: hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("reaper-lock")') can take over.
        allow_session_lock_restore = true,
        -- Adaptive sync only for a fullscreen game or video: smooth frames
        -- without tearing, and no flicker on the desktop. Settings > Access
        -- turns it off for a screen that flickers.
        vrr = 3,
    },
    -- Apps made for X stay sharp at 125% and 150% instead of blurry; they draw
    -- at their own size (Steam has its own size in its settings).
    xwayland = { force_zero_scaling = true },
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        touchpad = { natural_scroll = true },
    },
})

-- The keyboard follows the layout picked when Reaper OS was installed (the
-- console's, in /etc/vconsole.conf) until you pick others in Settings.
local function console_layout()
    local f = io.open("/etc/vconsole.conf")
    if not f then return nil end
    local text = f:read("*a") or ""
    f:close()
    local km = text:match("KEYMAP=\"?([%w_.-]+)")
    if not km or km == "us" then return nil end
    local base = km:match("^([%w_]+)")
    if not base then return nil end
    local xkb = ({ uk = "gb", de_CH = "ch", trq = "tr", trf = "tr", jp106 = "jp", la = "latam", sv = "se", ["fr_CH"] = "ch" })[base] or base
    if not xkb:match("^[a-z][a-z0-9_]*$") then return nil end
    -- Layouts without Latin letters keep US beside them (Alt+Shift switches).
    if ({ ru = true, ua = true, by = true, bg = true, gr = true, il = true, ara = true, ir = true })[xkb] then
        return "us," .. xkb, "grp:alt_shift_toggle"
    end
    return xkb, ""
end
do
    local layout, options = console_layout()
    if layout then hl.config({ input = { kb_layout = layout, kb_options = options } }) end
end

-- "ash" eases out like settling dust; the shell uses the same curve
-- (Motion.qml), so the wallpaper's parallax moves with the windows.
hl.curve("ash", { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1.0 } } })
hl.curve("cinder", { type = "bezier", points = { { 0.55, 0.0 }, { 0.8, 0.2 } } })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "ash", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "cinder", style = "popin 94%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "ash" })
hl.animation({ leaf = "border", enabled = true, speed = 12, bezier = "ash" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 4, bezier = "ash" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 3, bezier = "cinder" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 5, bezier = "ash" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "ash", style = "slidefade 12%" })
-- The shell's own panels (bar, launcher, power menu, popups, notifications)
-- dither in and out themselves.
hl.animation({ leaf = "layers", enabled = false })
hl.animation({ leaf = "fadeLayers", enabled = false })

-- Windows stay crisp: no wobble, no glow.
hl.window_rule({
    name = "reaper-crisp-windows",
    match = { class = ".*" },
    no_wobble = true,
    no_glow = true,
})

-- Dialogs float over their app instead of taking half the screen: file
-- pickers and Save As (the portal's and an app's own), and the small tools
-- that open from the bar and Settings.
hl.window_rule({
    name = "reaper-float-dialogs",
    match = { title = "^(Open|Save|Open Files?|Open Folder|Save File|Save As|Save Image|Select a File|Select Folder|Choose Files?|File Upload|Export|Import)(\\.\\.\\.|…)?$" },
    float = true,
})
hl.window_rule({
    name = "reaper-float-tools",
    match = { class = "^(xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|pavucontrol|nm-connection-editor|blueman-manager|system-config-printer|hyprpolkitagent)$" },
    float = true,
})
-- A video popped out of the browser stays small in the corner, on every
-- workspace, at its own shape.
hl.window_rule({
    name = "reaper-picture-in-picture",
    match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    float = true,
    pin = true,
    keep_aspect_ratio = true,
    move = "monitor_w-window_w-24 monitor_h-window_h-24",
})

-- Steam's small windows (friends, settings, a game's properties, the
-- installer) float over the library instead of each taking half the screen,
-- and its "friend is now online" toasts sit in the corner without taking
-- the keyboard from your game.
hl.window_rule({
    name = "reaper-steam-small-windows",
    match = { class = "^steam$", title = "^(Friends List|Steam Settings|Special Offers|Steam - News.*|Game Servers|Players|Screenshot Manager|Steam Guard.*|Properties - .*|Product Activation|Install - .*|Uninstall .*|Steam - Self Updater)$" },
    float = true,
})
hl.window_rule({
    name = "reaper-steam-toasts",
    match = { class = "^steam$", title = "^notificationtoasts_[0-9]+_desktop$" },
    float = true,
    pin = true,
    no_initial_focus = true,
    move = "monitor_w-window_w-24 monitor_h-window_h-24",
})

-- The bar a browser shows while it shares your screen or camera ("Stop
-- sharing") floats small at the top instead of taking half the screen, and
-- stays on every workspace so you can always stop it.
hl.window_rule({
    name = "reaper-sharing-indicator",
    match = { title = "^(.* — Sharing Indicator|.* - Sharing Indicator|.* is sharing (your screen|a window|a tab)\\.?)$" },
    float = true,
    pin = true,
    no_initial_focus = true,
    move = "monitor_w*0.5-window_w*0.5 40",
})

local mod = "SUPER"
local function key(k) return mod .. " + " .. k end

hl.bind(key("Return"), hl.dsp.exec_cmd("reaper-terminal"))
hl.bind(key("L"), hl.dsp.exec_cmd("reaper-lock"))
hl.bind(key("SPACE"), hl.dsp.global("reaper:launcher"))
hl.bind(key("Escape"), hl.dsp.global("reaper:session"))
hl.bind(key("A"), hl.dsp.global("reaper:settings"))
hl.bind(key("D"), hl.dsp.global("reaper:dashboard"))
hl.bind(key("Tab"), hl.dsp.global("reaper:overview"))
-- Alt+Tab as on every other desktop: the next window on this screen, raised;
-- with Shift, the one before.
hl.bind("ALT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next({}))
    hl.dispatch(hl.dsp.window.bring_to_top())
end)
hl.bind("ALT + SHIFT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
    hl.dispatch(hl.dsp.window.bring_to_top())
end)
-- On a touchpad: three fingers sideways move between workspaces, following
-- the fingers, three fingers up open the overview (Super+Tab) and three
-- down the launcher.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up", action = function()
    hl.dispatch(hl.dsp.global("reaper:overview"))
end })
hl.gesture({ fingers = 3, direction = "down", action = function()
    hl.dispatch(hl.dsp.global("reaper:launcher"))
end })
-- Four fingers are for the window under them: sideways to the next or the
-- one before (Alt+Tab), up to fill the screen and keep the bar (Super+Shift+F,
-- again to put it back), down to close it. The close follows the fingers
-- and the window fades as they go; lift them early and it stays.
hl.gesture({ fingers = 4, direction = "right", action = function()
    hl.dispatch(hl.dsp.window.cycle_next({}))
    hl.dispatch(hl.dsp.window.bring_to_top())
end })
hl.gesture({ fingers = 4, direction = "left", action = function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
    hl.dispatch(hl.dsp.window.bring_to_top())
end })
hl.gesture({ fingers = 4, direction = "up", action = "fullscreen", mode = "maximize" })
hl.gesture({ fingers = 4, direction = "down", action = "close" })
hl.bind(key("comma"), hl.dsp.global("reaper:preferences"))
hl.bind(key("slash"), hl.dsp.global("reaper:keys"))
hl.bind(key("Q"), hl.dsp.window.close())
-- Super+Shift+Q ends a window whose app stopped answering, without asking
-- it first (Super+Q asks, and a frozen app never replies).
hl.bind(key("SHIFT + Q"), hl.dsp.window.kill())
hl.bind(key("SHIFT + E"), hl.dsp.exit())
hl.bind(key("ALT + S"), hl.dsp.exec_cmd("reaper-assist screen-reader"))
-- The magnifier: Super+= looks closer around the pointer, Super+- less
-- close, Super+0 back to normal size. Up to eight times.
local zoom = 1
local function magnify(to)
    zoom = math.max(1, math.min(8, to))
    if zoom < 1.1 then zoom = 1 end
    hl.config({ cursor = { zoom_factor = zoom } })
end
hl.bind(key("equal"), function() magnify(zoom * 1.5) end)
hl.bind(key("minus"), function() magnify(zoom / 1.5) end)
hl.bind(key("0"), function() magnify(1) end)
-- Three fingers pinched apart zoom in the same way, together zoom back out.
-- Two-finger pinches stay with the app, for maps and photos.
hl.gesture({ fingers = 3, direction = "pinchout", action = function() magnify(zoom * 1.5) end })
hl.gesture({ fingers = 3, direction = "pinchin", action = function() magnify(zoom / 1.5) end })
hl.bind(key("F"), hl.dsp.window.fullscreen())
-- Super+Shift+F: the window fills the screen but the bar stays (and again to undo).
hl.bind(key("SHIFT + F"), hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(key("T"), hl.dsp.window.float({ action = "toggle" }))
-- Super+K keeps a window on top, over every workspace (a video, a calculator,
-- notes to copy from), floating it first since only a floating window can
-- stay on top. Again to let it go back.
local function told(title, body)
    hl.dispatch(hl.dsp.exec_cmd("notify-send -a 'Reaper OS' -t 2000 '" .. title .. "' '" .. body .. "'"))
end
hl.bind(key("K"), function()
    local w = hl.get_active_window()
    if not w then return end
    if w.pinned then
        hl.dispatch(hl.dsp.window.pin({ action = "off" }))
        told("Back with the others", "Super+T tiles it again.")
    else
        if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "on" })) end
        hl.dispatch(hl.dsp.window.pin({ action = "on" }))
        told("Kept on top", "It stays over every workspace. Super+K lets it go.")
    end
end)
hl.bind(key("V"), hl.dsp.global("reaper:clipboard"))
-- What's busy: apps by CPU and memory, and ending one, where Windows keeps it.
hl.bind("CTRL + SHIFT + Escape", hl.dsp.global("reaper:busy"))
hl.bind(key("period"), hl.dsp.global("reaper:emoji"))
hl.bind(key("N"), hl.dsp.global("reaper:notes"))

-- The reaper: summon the Wraith, back to Ember, quiet.
hl.bind(key("SHIFT + D"), hl.dsp.exec_cmd("qs -p /usr/share/deathreaper/quickshell ipc call deathreaper toggle"))
hl.bind(key("CTRL + D"), hl.dsp.exec_cmd("qs -p /usr/share/deathreaper/quickshell ipc call deathreaper ember"))

for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(key(d), hl.dsp.focus({ direction = d }))
    hl.bind(key("SHIFT + " .. d), hl.dsp.window.move({ direction = d }))
end
-- Super+Ctrl and an arrow: the window grows or shrinks that way, held to keep going.
local grow = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
for d, by in pairs(grow) do
    hl.bind(key("CTRL + " .. d), hl.dsp.window.resize({ x = by[1], y = by[2], relative = true }), { repeating = true })
end
-- Super and the wheel walk through the workspaces that have windows.
hl.bind(key("mouse_down"), hl.dsp.focus({ workspace = "e+1" }))
hl.bind(key("mouse_up"), hl.dsp.focus({ workspace = "e-1" }))
-- The pocket: a window kept out of the way, there over anything on Super+`.
hl.bind(key("grave"), hl.dsp.workspace.toggle_special("pocket"))
hl.bind(key("SHIFT + grave"), hl.dsp.window.move({ workspace = "special:pocket" }))

for i = 1, 5 do
    hl.bind(key(i), hl.dsp.focus({ workspace = i }))
    hl.bind(key("SHIFT + " .. i), hl.dsp.window.move({ workspace = i }))
end

hl.bind("Print", hl.dsp.global("reaper:screenshot"))
hl.bind("SHIFT + Print", hl.dsp.global("reaper:screenshot-screen"))
hl.bind(key("SHIFT + S"), hl.dsp.global("reaper:capture"))
hl.bind(key("SHIFT + R"), hl.dsp.global("reaper:record"))
hl.bind(key("SHIFT + M"), hl.dsp.global("reaper:markup"))
hl.bind(key("SHIFT + C"), hl.dsp.global("reaper:colour"))
hl.bind(key("SHIFT + T"), hl.dsp.global("reaper:text"))
hl.bind(key("SHIFT + B"), hl.dsp.global("reaper:code"))
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
-- Super+M mutes the microphone too, for keyboards without a mic key; the
-- popup at the bottom says which way it went.
hl.bind(key("M"), hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("reaper-brightness up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("reaper-brightness down"), { locked = true, repeating = true })
hl.bind("XF86AudioPlay", hl.dsp.global("reaper:playpause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.global("reaper:playpause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.global("reaper:next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.global("reaper:previous"), { locked = true })
hl.bind("XF86AudioStop", hl.dsp.global("reaper:playpause"), { locked = true })
-- The keyboard's own light, a step at a time (most have two or three).
hl.bind("XF86KbdBrightnessUp", hl.dsp.exec_cmd("reaper-brightness keys up"), { locked = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("reaper-brightness keys down"), { locked = true })
-- The calculator and search keys open the launcher, which does sums,
-- conversions and finding things.
hl.bind("XF86Calculator", hl.dsp.global("reaper:launcher"))
-- The airplane key: every radio off, or back on (Bluetooth only if it was on).
hl.bind("XF86RFKill", hl.dsp.exec_cmd("reaper-settings airplane toggle"), { locked = true })
hl.bind("XF86Search", hl.dsp.global("reaper:launcher"))
-- The touchpad key: off while a mouse does the work, or back on. Some
-- laptops send it with Super+Ctrl held, as Windows expects.
hl.bind("XF86TouchpadToggle", hl.dsp.exec_cmd("reaper-settings touchpad toggle"), { locked = true })
hl.bind("SUPER + CTRL + XF86TouchpadToggle", hl.dsp.exec_cmd("reaper-settings touchpad toggle"), { locked = true })
hl.bind("XF86TouchpadOn", hl.dsp.exec_cmd("reaper-settings touchpad on"), { locked = true })
hl.bind("XF86TouchpadOff", hl.dsp.exec_cmd("reaper-settings touchpad off"), { locked = true })
-- A 2-in-1's rotation lock button: hold the screen as it is, or let it turn.
hl.bind("XF86RotationLockToggle", hl.dsp.exec_cmd("reaper-rotate toggle"), { locked = true })
-- Caps Lock and Num Lock say which way they went on the popup, for keyboards
-- with no light for them. The key still reaches the app.
hl.bind("Caps_Lock", hl.dsp.exec_cmd("reaper-lockkeys caps"), { non_consuming = true, release = true, ignore_mods = true })
hl.bind("Num_Lock", hl.dsp.exec_cmd("reaper-lockkeys num"), { non_consuming = true, release = true, ignore_mods = true })
-- What a second screen shows, in turn: side by side, the same picture, only
-- the other screen, only the laptop's (reaper-project).
hl.bind(key("P"), hl.dsp.exec_cmd("reaper-project"))
hl.bind("XF86Display", hl.dsp.exec_cmd("reaper-project"))
-- A laptop with another screen plugged in: shutting the lid turns its own
-- screen off instead of leaving windows under the lid (reaper-lid).
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("reaper-lid close"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("reaper-lid open"), { locked = true })

hl.bind(key("mouse:272"), hl.dsp.window.drag(), { mouse = true })
hl.bind(key("mouse:273"), hl.dsp.window.resize(), { mouse = true })

-- Screens, the keyboard and the pointer as you set them in Settings (Super+comma); it
-- writes ~/.config/reaper-os/settings.lua. A broken line there is skipped.
do
    local base = os.getenv("XDG_CONFIG_HOME")
    if not base or base == "" then base = (os.getenv("HOME") or "") .. "/.config" end
    local mine = base .. "/reaper-os/settings.lua"
    local f = io.open(mine)
    if f then
        for line in f:lines() do
            if line:match("^hl%.") then
                local chunk = load(line, "settings.lua", "t")
                if chunk then pcall(chunk) end
            end
        end
        f:close()
    end
end
