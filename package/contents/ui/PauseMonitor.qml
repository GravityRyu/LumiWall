// SPDX-License-Identifier: BSD-2-Clause
pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models
import org.kde.kwindowsystem
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

Item {
    id: monitor
    visible: false

    required property rect screenGeometry
    property bool pauseFullscreen: true
    property bool pauseMaximized: true
    property bool pauseLocked: true
    readonly property bool paused: (pauseLocked && saver.locked)
                                   || (!KWindowSystem.showingDesktop && covered)

    readonly property bool covered: {
        for (let i = 0; i < windows.count; ++i) {
            if (windows.objectAt(i)?.coversDesktop)
                return true
        }
        return false
    }

    TaskManager.ActivityInfo {
        id: activities
    }

    Instantiator {
        id: windows
        active: (monitor.pauseFullscreen || monitor.pauseMaximized)
                && monitor.screenGeometry.width > 0 && monitor.screenGeometry.height > 0

        model: TaskManager.TasksModel {
            groupMode: TaskManager.TasksModel.GroupDisabled
            screenGeometry: monitor.screenGeometry
            filterByScreen: true
            filterByCurrentVirtualDesktop: true
            activity: activities.currentActivity
            filterByActivity: true
            filterMinimized: true
        }

        delegate: QtObject {
            required property var model
            readonly property bool coversDesktop: model.IsWindow && !model.IsMinimized
                && (model.IsFullScreen ? monitor.pauseFullscreen
                                       : monitor.pauseMaximized && model.IsMaximized)
        }
    }

    DBus.SignalWatcher {
        id: saver
        busType: DBus.BusType.Session
        service: "org.freedesktop.ScreenSaver"
        path: "/ScreenSaver"
        iface: "org.freedesktop.ScreenSaver"

        property bool locked: false
        property bool receivedChange: false

        function dbusActiveChanged(active) {
            receivedChange = true
            locked = active
        }

        // Plasma can restart while the session is locked. A newer signal
        // takes precedence over a delayed reply to this initial query.
        Component.onCompleted: DBus.SessionBus.asyncCall({
            service: saver.service, path: saver.path, iface: saver.iface, member: "GetActive"
        }, reply => {
            if (!saver.receivedChange)
                saver.locked = reply.value
        }, error => {
            // No session locker (e.g. in a preview shell). Keep listening.
        })
    }
}
