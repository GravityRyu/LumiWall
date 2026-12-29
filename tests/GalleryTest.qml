// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls as Controls

Controls.ApplicationWindow {
    id: win
    width: 660
    height: 480
    visible: true
    Rectangle {
        id: surface
        anchors.fill: parent
        color: win.palette.window
    }
    readonly property string first: Qt.resolvedUrl("test.mp4").toString()
    readonly property string second: Qt.resolvedUrl("test2.mp4").toString()
    property int failures: 0
    function test(ok, label) {
        if (!ok) ++failures
        console.log("GALLERY", ok ? "PASS" : "FAIL", label)
    }
    Loader {
        id: page
        parent: surface
        anchors.fill: parent
        anchors.margins: 12
        source: "package/contents/ui/config.qml"
        onLoaded: {
            item.importFiles([win.first, win.second, win.first, "file:///broken.txt", "https://example.org/video.mp4"])
            win.test(item.cfg_Source === win.first && JSON.parse(item.cfg_Library).length === 2, "import dedup local MP4 only")
            item.toggleFavorite(win.second)
            item.importFiles([win.first])
            win.test(item.videos[1].favorite && item.cfg_Source === win.first, "favorite persists")
            item.cfg_Fit = 1
            item.cfg_PauseMaximized = false
            capture.start()
        }
        onStatusChanged: if (status === Loader.Error) {
            win.test(false, "load config.qml")
            Qt.quit()
        }
    }
    Timer {
        id: capture
        interval: 4000
        onTriggered: {
            const cfg = page.item
            win.test(cfg.thumbnails.cache[win.first]?.url && cfg.thumbnails.cache[win.second]?.url, "two thumbnail captures")
            surface.grabToImage(result => {
                win.test(result.saveToFile("gallery.png"), "gallery.png")
                cfg.favoritesOnly = true
                win.test(cfg.filteredVideos.length === 1 && cfg.filteredVideos[0].url === win.second, "favorites filter")
                cfg.removeVideo(win.first)
                win.test(cfg.cfg_Source === win.second && cfg.videos.length === 1, "active removal")
                cfg.removeVideo(win.second)
                win.test(cfg.cfg_Source === "" && cfg.cfg_Library === "[]", "empty state")
                console.log("GALLERY FAILURES", win.failures)
                Qt.quit()
            })
        }
    }
    Timer { interval: 12000; running: true; onTriggered: { win.test(false, "watchdog"); Qt.quit() } }
}
