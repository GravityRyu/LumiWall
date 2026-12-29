// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import "package/contents/ui"

Window {
    id: root
    width: 320
    height: 240
    visible: true
    title: "LumiWall lifecycle test"
    property int failures: 0
    property int phase: 0
    property double pausedAt: 0
    property var capture
    property string frameName
    property int frames: 0

    VideoLayer {
        id: video
        anchors.fill: parent
        source: "https://invalid.invalid/no.mp4"
    }

    function check(ok, message) {
        if (!ok) ++failures
        console.log("LIFECYCLE", ok ? "PASS" : "FAIL", message,
                    "loaded", video.loaded, "paused", video.paused, "error", video.hasError)
    }

    // The generated test fixtures contain saturated color bars. Check the actual
    // captured pixels, since a dark fallback or an empty PNG is not a frame.
    Canvas {
        id: probe
        width: 32
        height: 24
        x: -64
        onImageLoaded: requestPaint()
        onPaint: {
            if (!root.capture || !isImageLoaded(root.capture.url)) return
            const ctx = getContext("2d")
            ctx.drawImage(root.capture.url.toString(), 0, 0, width, height)
            const pixels = ctx.getImageData(0, 0, width, height).data
            let colorful = 0
            for (let i = 0; i < pixels.length; i += 4) {
                const [r,g,b] = [pixels[i], pixels[i+1], pixels[i+2]]
                if (Math.max(r,g,b) - Math.min(r,g,b) > 50) ++colorful
            }
            root.check(colorful > 24, root.frameName + " color pixels=" + colorful)
            ++root.frames
            unloadImage(root.capture.url)
            root.capture = null
        }
    }

    function grab(name) {
        frameName = "life-" + name + ".png"
        const ok = video.grabToImage(result => {
            check(result.saveToFile(frameName), frameName)
            capture = result
            probe.loadImage(result.url)
            probe.requestPaint()
        })
        if (!ok) check(false, "grab " + name)
    }

    Timer {
        id: step
        interval: 200
        running: true
        function next(ms) {
            interval = ms
            restart()
        }
        onTriggered: {
            switch (root.phase++) {
            case 0:
                root.check(video.hasError && !video.loaded, "reject HTTPS")
                video.source = Qt.resolvedUrl("missing-lumiwall.mp4")
                next(1000)
                break
            case 1:
                root.check(video.hasError && !video.loaded, "missing file")
                video.source = Qt.resolvedUrl("test.mp4")
                next(1100)
                break
            case 2:
                root.check(!video.hasError && video.loaded, "recover and play")
                root.grab("playing")
                next(300)
                break
            case 3:
                video.paused = true
                root.pausedAt = Date.now()
                next(600)
                break
            case 4:
                root.check(video.loaded && !video.hasError, "short pause keeps player")
                root.grab("paused")
                next(31500)
                break
            case 5:
                root.check(!video.loaded && !video.hasError, "released after " + (Date.now()-root.pausedAt) + "ms")
                root.grab("poster")
                next(500)
                break
            case 6:
                video.paused = false
                next(1000)
                break
            case 7:
                root.check(video.loaded && !video.hasError, "resume player")
                root.grab("resumed")
                next(500)
                break
            case 8:
                video.paused = true
                video.fit = 1
                video.source = Qt.resolvedUrl("test2.mp4")
                next(300)
                break
            case 9:
                root.check(!video.loaded && !video.hasError, "switch while paused")
                video.paused = false
                next(800)
                break
            case 10:
                root.check(video.loaded && !video.hasError, "play second MP4")
                root.grab("switched")
                next(800)
                break
            default:
                root.check(root.frames === 5, "checked " + root.frames + "/5 frames")
                console.log("LIFECYCLE FAILURES", root.failures)
                Qt.quit()
            }
        }
    }
    Timer {
        interval: 50000
        running: true
        onTriggered: {
            root.check(false, "timeout")
            Qt.quit()
        }
    }
}
