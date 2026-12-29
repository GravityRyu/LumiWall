// SPDX-License-Identifier: BSD-2-Clause
pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia

Rectangle {
    id: root
    color: "#101114"
    clip: true

    property url source
    property int fit: 0 // 0 crop, 1 fit, 2 stretch
    property bool paused: false
    readonly property string errorMessage: playback.failure
    readonly property bool hasError: errorMessage !== ""
    readonly property bool loaded: playback.active && playback.status === Loader.Ready

    // Each source owns a new player. A position and poster survive deep pause
    // only for the same source. Never bind the old decoder to the new URL.
    function selectSource() {
        playback.active = false
        playback.failure = ""
        playback.resumeAt = 0
        playback.poster = null
        if (!source.toString())
            return
        if (!/^file:\/\/\/[^?#]+\.mp4$/i.test(source.toString())) {
            playback.failure = "请选择本地 MP4 视频文件"
            return
        }
        playback.active = !paused
    }

    Component.onCompleted: {
        playback.initialized = true
        selectSource()
    }
    onSourceChanged: {
        if (playback.initialized)
            selectSource()
    }
    onPausedChanged: {
        if (!playback.initialized || hasError || !source.toString())
            return
        if (playback.item)
            playback.item.syncPlayback()
        else if (!paused)
            playback.active = true
    }

    Loader {
        id: playback
        anchors.fill: parent
        active: false
        property bool initialized: false
        property string failure: ""
        property double resumeAt: 0
        // Retain the grab result while its image:// URL is displayed.
        property var poster: null

        onLoaded: item.openVideo(root.source)
        onStatusChanged: {
            if (status === Loader.Error)
                failure = "视频播放组件加载失败"
        }

        sourceComponent: VideoOutput {
            id: surface
            fillMode: root.fit === 1 ? VideoOutput.PreserveAspectFit
                    : root.fit === 2 ? VideoOutput.Stretch : VideoOutput.PreserveAspectCrop
            endOfStreamPolicy: VideoOutput.KeepLastFrame

            function openVideo(url) {
                player.source = url
                syncPlayback()
            }

            function syncPlayback() {
                deadline.stop()
                if (root.paused) {
                    player.pause()
                    idle.restart()
                } else {
                    idle.stop()
                    player.play()
                }
            }

            function fail(message) {
                if (playback.item !== surface || root.hasError)
                    return
                playback.failure = message
                playback.poster = null
                // Leave the player's signal handler before destroying it.
                Qt.callLater(() => {
                    if (playback.item === surface)
                        playback.active = false
                })
            }

            MediaPlayer {
                id: player
                videoOutput: surface
                loops: MediaPlayer.Infinite
                // No AudioOutput. The wallpaper must not create an audio stream.
                onErrorOccurred: (code, detail) => {
                    if (code === MediaPlayer.NoError)
                        return
                    const reason = code === MediaPlayer.FormatError ? "不支持此视频编码或格式"
                                 : code === MediaPlayer.AccessDeniedError ? "没有权限读取此视频"
                                 : "无法播放视频，请检查文件是否存在或已损坏"
                    surface.fail(detail ? reason + "（" + detail + "）" : reason)
                }
                onMediaStatusChanged: {
                    if (playback.item !== surface)
                        return
                    if (mediaStatus === MediaPlayer.InvalidMedia) {
                        surface.fail("视频文件无效或无法解码")
                        return
                    }
                    if (mediaStatus !== MediaPlayer.LoadedMedia && mediaStatus !== MediaPlayer.BufferedMedia)
                        return
                    if (!hasVideo) {
                        surface.fail("此 MP4 文件没有视频轨道")
                        return
                    }
                    if (playback.resumeAt > 0 && seekable && duration > 0) {
                        const target = playback.resumeAt
                        playback.resumeAt = 0
                        if (target < duration)
                            position = target
                    }
                    if (root.paused && playbackState === MediaPlayer.PlayingState)
                        pause()
                }
            }

            onSourceRectChanged: {
                if (sourceRect.width > 0 && playback.item === surface)
                    playback.poster = null
            }

            Timer {
                id: idle
                interval: 30000
                onTriggered: {
                    if (!root.paused || playback.item !== surface)
                        return
                    playback.resumeAt = player.position
                    const size = Math.max(surface.width, surface.height)
                    const scale = Math.min(1, 1280 / Math.max(1, size))
                    const target = Qt.size(Math.max(1, Math.round(surface.width * scale)),
                                           Math.max(1, Math.round(surface.height * scale)))
                    // On a hidden desktop the scene graph may stop drawing.
                    // Release the decoder even if the grab never completes.
                    deadline.start()
                    if (!surface.visible || !size || !surface.sourceRect.width
                            || !surface.grabToImage(result => {
                                if (!deadline.running || !root.paused || playback.item !== surface)
                                    return
                                playback.poster = result
                                playback.active = false
                            }, target))
                        playback.active = false
                }
            }
            Timer {
                id: deadline
                interval: 750
                onTriggered: {
                    if (root.paused && playback.item === surface)
                        playback.active = false
                }
            }
        }
    }

    Image {
        anchors.fill: parent
        source: playback.poster?.url ?? ""
        cache: false
        fillMode: Image.PreserveAspectCrop
    }

    Text {
        anchors.centerIn: parent
        width: Math.min(520, parent.width * 0.85)
        visible: root.hasError
        text: root.errorMessage
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        color: "#f0f2f5"
    }
}
