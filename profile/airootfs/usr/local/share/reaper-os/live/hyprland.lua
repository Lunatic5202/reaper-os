-- Reaper OS live session: the normal Reaper desktop plus the installer key.
require("/usr/share/reaper-os/hypr/hyprland")

-- The installer window; the terminal one if the desktop shell isn't up.
hl.bind("SUPER + I", hl.dsp.exec_cmd('qs -p /usr/share/reaper-os/quickshell ipc call installer open || reaper-terminal --title "Install Reaper OS" reaper-install'))
hl.on("hyprland.start", function()
    hl.exec_cmd('sleep 3 && notify-send --app-name=Reaper "Reaper OS live" "Press Super+I to install to this computer. Nothing is written to disk until the last step."')
end)
