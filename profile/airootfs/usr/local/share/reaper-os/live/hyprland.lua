-- Reaper OS live session: the normal Reaper desktop plus the installer key.
require("/usr/share/reaper-os/hypr/hyprland")

hl.bind("SUPER + I", hl.dsp.exec_cmd('reaper-terminal --title "Install Reaper OS" reaper-install'))
hl.on("hyprland.start", function()
    hl.exec_cmd('sleep 3 && notify-send --app-name=Reaper "Reaper OS live" "Press Super+I to install to this computer. Nothing is written to disk until you choose Install."')
end)
