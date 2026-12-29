// SPDX-License-Identifier: BSD-2-Clause
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Templates as T
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root
    property var configDialog
    property var wallpaperConfiguration
    property var parentLayout
    property var screen
    property string cfg_Source: ""
    property string cfg_Library: "[]"
    property int cfg_Fit: 0
    property bool cfg_PauseFullscreen: true
    property bool cfg_PauseMaximized: true
    property bool cfg_PauseLocked: true
    signal configurationChanged()
    property alias thumbnails: queue
    property alias favoritesOnly: favorites.checked
    readonly property var filteredVideos: favoritesOnly ? videos.filter(item => item.favorite) : videos

    readonly property int gap: Kirigami.Units.smallSpacing
    readonly property int inset: gap * 3

    component GalleryAction: T.AbstractButton {
        id: glyphButton
        required property color ink
        required property string hint
        Layout.preferredWidth: Kirigami.Units.gridUnit * 1.6
        Layout.fillHeight: true
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Accessible.name: hint
        Controls.ToolTip.text: hint
        Controls.ToolTip.visible: hovered
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            color: glyphButton.ink
            radius: 3
            opacity: glyphButton.down ? 0.3 : glyphButton.hovered || glyphButton.visualFocus ? 0.16 : 0
        }
        Text {
            anchors.centerIn: parent
            text: glyphButton.text
            color: glyphButton.ink
            font.pixelSize: Kirigami.Units.gridUnit
        }
    }
    readonly property var videos: {
        try {
            const data = JSON.parse(cfg_Library || "[]")
            if (Array.isArray(data))
                return data.filter(item => item && isLocalMp4(item.url))
        } catch (e) {
            console.warn("LumiWall: invalid MP4 library", e)
        }
        return []
    }

    function isLocalMp4(value): bool {
        return typeof value === "string" && /^file:\/\/\/[^?#]+\.mp4$/i.test(value)
    }

    function displayName(url: string): string {
        const name = url.substring(url.lastIndexOf("/") + 1)
        try { return decodeURIComponent(name) } catch (e) { return name }
    }

    function importFiles(urls): void {
        const list = videos.slice()
        let first = ""
        let skipped = false
        for (const entry of urls) {
            const url = entry.toString()
            if (!isLocalMp4(url)) {
                skipped = true
                continue
            }
            if (!first) first = url
            if (!list.some(item => item.url === url))
                list.push({url, favorite: false})
        }
        warning.visible = skipped
        if (!first) return
        favorites.checked = false
        cfg_Library = JSON.stringify(list)
        cfg_Source = first
        gallery.positionViewAtIndex(list.findIndex(item => item.url === first), GridView.Contain)
    }

    function toggleFavorite(url: string): void {
        cfg_Library = JSON.stringify(videos.map(item => item.url === url ?
            {url, favorite: !item.favorite} : item))
    }

    function removeVideo(url: string): void {
        const remaining = videos.filter(item => item.url !== url)
        cfg_Library = JSON.stringify(remaining)
        if (cfg_Source === url)
            cfg_Source = remaining.length ? remaining[0].url : ""
    }

    FileDialog {
        id: chooser
        title: "选择 MP4 壁纸"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["MP4 视频 (*.mp4 *.MP4)"]
        onAccepted: root.importFiles(selectedFiles)
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: root.inset
        Layout.rightMargin: root.inset
        Controls.Button {
            text: "添加 MP4…"
            icon.name: "list-add"
            onClicked: chooser.open()
        }
        Controls.Button {
            id: favorites
            checkable: true
            text: root.width < 390 ? "★" : "★ 只看收藏"
            Accessible.name: "只看收藏"
            Controls.ToolTip.visible: hovered
            Controls.ToolTip.text: "只看收藏"
        }
        Item { Layout.fillWidth: true }
        Controls.ComboBox {
            Accessible.name: "显示方式"
            model: ["等比裁剪", "完整显示", "拉伸铺满"]
            currentIndex: root.cfg_Fit
            onActivated: index => root.cfg_Fit = index
        }
    }

    Kirigami.InlineMessage {
        id: warning
        Layout.fillWidth: true
        Layout.leftMargin: root.inset
        Layout.rightMargin: root.inset
        type: Kirigami.MessageType.Warning
        text: "已跳过不支持的文件。请选择本地 MP4 视频。"
        showCloseButton: true
    }

    DropArea {
        Layout.fillWidth: true
        Layout.leftMargin: root.inset - root.gap
        Layout.rightMargin: root.inset - root.gap
        Layout.fillHeight: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 13
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        onDropped: drop => {
            if (drop.hasUrls) root.importFiles(drop.urls)
        }

        GridView {
            id: gallery
            anchors.fill: parent
            clip: true
            model: root.filteredVideos
            readonly property real usableWidth: Math.max(1, width - Kirigami.Units.largeSpacing * 2)
            cellWidth: Math.floor(usableWidth / Math.max(1, Math.floor(usableWidth / (Kirigami.Units.gridUnit * 10))))
            cellHeight: Math.round((cellWidth - root.gap * 4) * 9 / 16) + Kirigami.Units.gridUnit * 2 + root.gap * 4
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Item {
                id: tile
                required property var modelData
                readonly property string path: modelData.url
                readonly property bool selected: path === root.cfg_Source
                readonly property var thumb: queue.cache[path]
                readonly property color ink: selected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                width: gallery.cellWidth
                height: gallery.cellHeight
                clip: true
                Component.onCompleted: queue.request(path)

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: root.gap
                    color: tile.selected ? Kirigami.Theme.highlightColor : Kirigami.Theme.alternateBackgroundColor
                    radius: root.gap
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: root.gap * 2
                    T.AbstractButton {
                        id: choose
                        anchors.top: parent.top
                        anchors.bottom: caption.top
                        width: parent.width
                        clip: true
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: root.displayName(tile.path)
                        Accessible.checked: tile.selected
                        Accessible.checkable: true
                        hoverEnabled: true
                        onClicked: root.cfg_Source = tile.path
                        Controls.ToolTip.visible: hovered
                        Controls.ToolTip.text: tile.path
                        Image {
                            anchors.fill: parent
                            source: tile.thumb ? tile.thumb.url : ""
                            fillMode: Image.PreserveAspectCrop
                            clip: true
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                visible: !tile.thumb
                                source: tile.thumb === null ? "image-missing" : "video-x-generic"
                                width: Kirigami.Units.iconSizes.medium
                                height: width
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: choose.visualFocus
                            color: "transparent"
                            border.width: 2
                            border.color: Kirigami.Theme.focusColor
                        }
                    }
                    RowLayout {
                        id: caption
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Kirigami.Units.gridUnit * 2
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: root.displayName(tile.path)
                            textFormat: Text.PlainText
                            elide: Text.ElideMiddle
                            color: tile.ink
                            TapHandler { onTapped: root.cfg_Source = tile.path }
                        }
                        GalleryAction {
                            ink: tile.ink
                            hint: tile.modelData.favorite ? "取消收藏" : "收藏"
                            text: tile.modelData.favorite ? "★" : "☆"
                            onClicked: root.toggleFavorite(tile.path)
                        }
                        GalleryAction {
                            ink: tile.ink
                            text: "×"
                            hint: "从壁纸库移除，保留原文件"
                            onClicked: root.removeVideo(tile.path)
                        }
                    }
                }
            }
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width
            visible: gallery.count === 0
            icon.name: favorites.checked ? "rating" : "video-x-generic"
            text: favorites.checked ? "还没有收藏的壁纸" : "将 MP4 拖到这里"
        }

        ThumbnailQueue { id: queue }
    }

    Flow {
        Layout.fillWidth: true
        Layout.leftMargin: root.inset
        Layout.rightMargin: root.inset
        Layout.bottomMargin: root.gap
        spacing: root.gap
        Controls.CheckBox {
            text: "全屏时暂停"
            checked: root.cfg_PauseFullscreen
            onToggled: root.cfg_PauseFullscreen = checked
        }
        Controls.CheckBox {
            text: "最大化时暂停"
            checked: root.cfg_PauseMaximized
            onToggled: root.cfg_PauseMaximized = checked
        }
        Controls.CheckBox {
            text: "锁屏时暂停"
            checked: root.cfg_PauseLocked
            onToggled: root.cfg_PauseLocked = checked
        }
    }
}
