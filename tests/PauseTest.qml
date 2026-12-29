// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Window
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager
import "package/contents/ui"

Window {
    id: test
    visible: true
    width: 320
    height: 240
    title: "LumiWall pause QA"
    property int failed: 0
    property string lockState: "pending"
    readonly property rect screenRect: Qt.rect(Screen.virtualX, Screen.virtualY, Screen.width, Screen.height)
    onVisibilityChanged: console.log("QA visibility", visibility)

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: console.log("QA task count", count)
    }

    PauseMonitor {
        id: monitor
        screenGeometry: test.screenRect
        onPausedChanged: console.log("QA paused", paused, "covered", covered, "at", screenGeometry)
    }
    PauseMonitor {
        id: other
        screenGeometry: Qt.rect(test.screenRect.x + 40000, test.screenRect.y, 1279, 719)
        onPausedChanged: console.log("QA other screen paused", paused)
    }
    PauseMonitor {
        id: lockOnly
        screenGeometry: test.screenRect
        pauseMaximized: false
        pauseFullscreen: false
    }

    Component.onCompleted: DBus.SessionBus.asyncCall({
        service: "org.freedesktop.ScreenSaver", path: "/ScreenSaver",
        iface: "org.freedesktop.ScreenSaver", member: "GetActive"
    }, reply => { test.lockState = reply.value ? "locked" : "unlocked" },
       error => { test.lockState = "missing" })

    function verify(name, expected) {
        const ok = monitor.paused === expected && !other.paused && !lockOnly.paused
                && (lockState === "unlocked" || lockState === "missing")
        console.log("QA", name, ok ? "PASS" : "FAIL", "expected", expected,
                    "actual", monitor.paused, "foreign", other.paused, "lockOnly", lockOnly.paused,
                    "dbus", lockState, "tasks", tasks.count, "screen", screenRect, "visibility", visibility)
        if (!ok)
            failed++
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        property int step: 0
        onTriggered: {
            switch (++step) {
            case 1:
                test.verify("normal", false)
                test.showMaximized()
                break
            case 2:
                test.verify("maximized", true)
                monitor.pauseMaximized = false
                break
            case 3:
                test.verify("ignore-maximized", false)
                test.showFullScreen()
                break
            case 4:
                test.verify("fullscreen", true)
                monitor.pauseFullscreen = false
                break
            case 5:
                test.verify("ignore-both", false)
                monitor.pauseFullscreen = true
                break
            case 6:
                test.verify("fullscreen-restored", true)
                test.showMinimized()
                break
            case 7:
                test.verify("minimized", false)
                test.showNormal()
                break
            case 8:
                test.verify("normal-restored", false)
                console.log("QA final failures", test.failed)
                Qt.exit(test.failed === 0 ? 0 : 1)
            }
        }
    }
}
