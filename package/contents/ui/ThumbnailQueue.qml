// SPDX-License-Identifier: BSD-2-Clause
pragma ComponentBehavior: Bound
import QtQuick
import QtMultimedia

// Decode at most one MP4 at a time, only while the settings page is open.
// A grab's image URL stays valid as long as we retain its ItemGrabResult.
Item {
    id: queue
    clip: true
    width: 1
    height: 1
    property var cache: ({})
    property var pending: []
    property string current: ""

    function request(url: string): void {
        if (url !== current && cache[url] === undefined && !pending.includes(url)) {
            pending.push(url)
            startNext.start()
        }
    }

    function finish(url, result) {
        if (current !== url) return
        cache[url] = result
        cacheChanged()
        current = ""
        startNext.restart()
    }

    Timer {
        id: startNext
        interval: 1
        onTriggered: {
            if (!queue.current && queue.pending.length > 0)
                queue.current = queue.pending.shift()
        }
    }

    Loader {
        active: queue.current !== ""
        x: -320
        sourceComponent: VideoOutput {
            id: preview
            width: 288
            height: 162
            fillMode: VideoOutput.PreserveAspectCrop
            endOfStreamPolicy: VideoOutput.KeepLastFrame
            property string file
            Component.onCompleted: {
                file = queue.current
                timeout.start()
                decoder.source = file
                decoder.play()
            }

            MediaPlayer {
                id: decoder
                videoOutput: preview
                onErrorOccurred: queue.finish(preview.file, null)
                onPositionChanged: {
                    if (decoder.position >= 200 && playing && preview.sourceRect.width > 0) {
                        pause()
                        capture.start()
                    }
                }
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.EndOfMedia)
                        capture.start()
                }
            }

            Timer {
                id: capture
                interval: 70
                onTriggered: {
                    const file = preview.file
                    if (preview.sourceRect.width <= 0 || !preview.grabToImage(
                            result => queue.finish(file, result), Qt.size(288, 162)))
                        queue.finish(file, null)
                }
            }

            Timer {
                id: timeout
                interval: 6000
                onTriggered: queue.finish(preview.file, null)
            }
        }
    }
}
