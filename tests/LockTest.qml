// SPDX-License-Identifier: BSD-2-Clause
// The mock must be running on this isolated session bus before starting qml6.
import QtQuick
import "package/contents/ui"

Window {
    id: test
    visible: true
    width: 200
    height: 100
    property int count: 0

    PauseMonitor {
        id: monitor
        screenGeometry: Qt.rect(0, 0, 200, 100)
        pauseFullscreen: false
        pauseMaximized: false

        onPausedChanged: {
            const step = ++test.count
            console.log("LOCK", step, "paused", paused)
            if (paused !== (step % 2 === 1)) {
                console.log("LOCK FAIL unexpected state")
                Qt.exit(1)
            }
        }
    }

    Timer {
        interval: 4200
        running: true
        onTriggered: {
            const ok = test.count === 4 && !monitor.paused
            console.log("LOCK", ok ? "PASS" : "FAIL", "transitions", test.count)
            Qt.exit(ok ? 0 : 1)
        }
    }
}
