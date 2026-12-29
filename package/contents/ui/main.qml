// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root
    anchors.fill: parent

    PauseMonitor {
        id: monitor
        // The wallpaper preview has no desktop containment.
        screenGeometry: root.parent?.screenGeometry
                        ?? Qt.rect(root.Screen.virtualX, root.Screen.virtualY,
                                   root.Screen.width, root.Screen.height)
        pauseFullscreen: root.configuration?.PauseFullscreen ?? true
        pauseMaximized: root.configuration?.PauseMaximized ?? true
        pauseLocked: root.configuration?.PauseLocked ?? true
    }

    VideoLayer {
        anchors.fill: parent
        source: root.configuration?.Source ?? ""
        fit: root.configuration?.Fit ?? 0
        paused: monitor.paused
    }
}
