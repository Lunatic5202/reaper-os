// How the desktop moves, in one place. REAPER_REDUCED_MOTION=1 makes every
// shell animation (panels, popups, parallax, day and night, the login slash)
// finish at once, for anyone motion bothers or machines that struggle.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool reduced: Quickshell.env("REAPER_REDUCED_MOTION") === "1"
    // A duration in ms, or 0 when motion is reduced.
    function ms(n) { return reduced ? 0 : n }
    // The curve Hyprland's own windows use ("ash" in hyprland.conf), so the
    // shell and the windows move as one.
    readonly property var ash: [0.25, 0.1, 0.25, 1.0, 1, 1]
}
