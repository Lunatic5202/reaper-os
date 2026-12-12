// The graveyard's scene.json files and the reaper's sprite sheet, read once
// and shared by the wallpaper on every screen and the lock screen.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: files
    readonly property string share: "/usr/share/reaper-os"
    property var night: null
    property var day: null
    property var dusk: null
    property var dawn: null
    property var sprites: null

    function parse(view) {
        try { return JSON.parse(view.text()) } catch (_) { return null }
    }

    FileView { id: nightFile; path: files.share + "/scene/scene.json"; onLoaded: files.night = files.parse(nightFile) }
    FileView { id: dayFile; path: files.share + "/scene-day/scene.json"; onLoaded: files.day = files.parse(dayFile) }
    FileView {
        id: duskFile
        path: files.share + "/scene-dusk/scene.json"
        printErrors: false
        onLoaded: files.dusk = files.parse(duskFile)
    }
    FileView {
        id: dawnFile
        path: files.share + "/scene-dawn/scene.json"
        printErrors: false
        onLoaded: files.dawn = files.parse(dawnFile)
    }
    FileView { id: spriteFile; path: files.share + "/companion/reaper.json"; onLoaded: files.sprites = files.parse(spriteFile) }
}
