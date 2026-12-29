import QtQuick
import QtQuick.Window
import "package/contents/ui"

Window {
    id: root
    width: 320
    height: 240
    minimumWidth: 320
    maximumWidth: 320
    minimumHeight: 240
    maximumHeight: 240
    visible: true
    color: "#000000"
    title: "PlaybackTest"

    property double startMs: 0
    property int nextStepIndex: 0
    property int pendingGrabs: 0
    property int savedCount: 0
    property int failedCount: 0
    property bool quitRequested: false
    property var savedFiles: []

    readonly property var steps: [
        // Phase 1: Initial playback (fit=0 crop), crossing the 2s loop boundary
        { atMs: 500,  type: "grab",  file: "01_play_fit0_0500ms.png",    tag: "play_cycle1_a" },
        { atMs: 1200, type: "grab",  file: "02_play_fit0_1200ms.png",    tag: "play_cycle1_b" },
        { atMs: 1800, type: "grab",  file: "03_play_fit0_1800ms.png",    tag: "play_cycle1_c" },
        { atMs: 2500, type: "grab",  file: "04_loop_fit0_2500ms.png",    tag: "play_cycle2_a" },
        { atMs: 3200, type: "grab",  file: "05_loop_fit0_3200ms.png",    tag: "play_cycle2_b" },

        // Phase 2: Pause at 3.5s and capture two frames 1s apart for pause verification
        { atMs: 3500, type: "state", paused: true,                       tag: "pause_at_3500ms" },
        { atMs: 4000, type: "grab",  file: "06_paused_1_4000ms.png",     tag: "paused_sample_1" },
        { atMs: 5000, type: "grab",  file: "07_paused_2_5000ms.png",     tag: "paused_sample_2" },

        // Phase 3: Resume playback, switch fit modes (1=fit, 2=stretch) and capture
        { atMs: 5300, type: "state", paused: false, fit: 1,              tag: "resume_fit1" },
        { atMs: 6000, type: "grab",  file: "08_resumed_fit1_6000ms.png", tag: "resumed_fit1_sample" },
        { atMs: 6400, type: "state", fit: 2,                             tag: "switch_fit2" },
        { atMs: 7200, type: "grab",  file: "09_resumed_fit2_7200ms.png", tag: "resumed_fit2_sample" },

        // Phase 4: Quit at 8s
        { atMs: 8000, type: "quit",                                      tag: "finish" }
    ]

    Item {
        id: stage
        anchors.fill: parent
        clip: true

        Rectangle {
            anchors.fill: parent
            color: "#000000"
        }

        VideoLayer {
            id: videoLayer
            anchors.fill: parent
            source: Qt.resolvedUrl("test.mp4")
            fit: 0
            paused: false
        }
    }

    Timer {
        id: stepTimer
        repeat: false
        onTriggered: root.processDueSteps()
    }

    Timer {
        id: safetyQuitTimer
        interval: 9500
        repeat: false
        running: true
        onTriggered: {
            console.warn("[PlaybackTest] Safety timeout reached; forcing Qt.quit() with pendingGrabs=" + root.pendingGrabs);
            Qt.quit();
        }
    }

    function elapsedMs() {
        return Math.round(Date.now() - startMs);
    }

    function resolveLocalPath(fileName) {
        var resolved = Qt.resolvedUrl(fileName).toString();
        if (resolved.indexOf("file://") === 0) {
            return decodeURIComponent(resolved.slice("file://".length));
        }
        return fileName;
    }

    function captureFrame(fileName, tag) {
        var requestedAt = elapsedMs();
        var grabSize = Qt.size(Math.round(stage.width), Math.round(stage.height));
        pendingGrabs += 1;

        var ok = stage.grabToImage(function(result) {
            var completedAt = elapsedMs();
            var targetPath = resolveLocalPath(fileName);
            var saved = result.saveToFile(targetPath);
            if (!saved && targetPath !== fileName) {
                saved = result.saveToFile(fileName);
                if (saved)
                    targetPath = fileName;
            }

            if (saved) {
                savedCount += 1;
                savedFiles.push(fileName);
                console.log("[PlaybackTest] GRAB_OK tag=" + tag
                            + " file=" + fileName
                            + " path=" + targetPath
                            + " reqMs=" + requestedAt
                            + " doneMs=" + completedAt
                            + " fit=" + videoLayer.fit
                            + " paused=" + videoLayer.paused);
            } else {
                failedCount += 1;
                console.error("[PlaybackTest] GRAB_SAVE_FAIL tag=" + tag
                              + " file=" + fileName
                              + " path=" + targetPath
                              + " reqMs=" + requestedAt
                              + " doneMs=" + completedAt);
            }

            pendingGrabs -= 1;
            tryQuit();
        }, grabSize);

        if (!ok) {
            pendingGrabs -= 1;
            failedCount += 1;
            console.error("[PlaybackTest] GRAB_SCHEDULE_FAIL tag=" + tag
                          + " file=" + fileName
                          + " reqMs=" + requestedAt);
            tryQuit();
        }
    }

    function runStep(step) {
        var now = elapsedMs();
        if (step.type === "state") {
            if (step.paused !== undefined)
                videoLayer.paused = step.paused;
            if (step.fit !== undefined)
                videoLayer.fit = step.fit;
            console.log("[PlaybackTest] STATE tag=" + step.tag
                        + " tMs=" + now
                        + " fit=" + videoLayer.fit
                        + " paused=" + videoLayer.paused);
        } else if (step.type === "grab") {
            captureFrame(step.file, step.tag);
        } else if (step.type === "quit") {
            console.log("[PlaybackTest] QUIT_REQUESTED tMs=" + now
                        + " pendingGrabs=" + pendingGrabs);
            quitRequested = true;
            tryQuit();
        }
    }

    function processDueSteps() {
        var now = elapsedMs();
        while (nextStepIndex < steps.length && steps[nextStepIndex].atMs <= now + 15) {
            var step = steps[nextStepIndex];
            nextStepIndex += 1;
            runStep(step);
        }
        scheduleNextStep();
    }

    function scheduleNextStep() {
        if (nextStepIndex >= steps.length)
            return;
        var delay = steps[nextStepIndex].atMs - elapsedMs();
        stepTimer.interval = Math.max(1, delay);
        stepTimer.start();
    }

    function tryQuit() {
        if (!quitRequested || pendingGrabs > 0)
            return;
        console.log("[PlaybackTest] SUMMARY tMs=" + elapsedMs()
                    + " saved=" + savedCount
                    + " failed=" + failedCount
                    + " files=" + savedFiles.join(","));
        Qt.quit();
    }

    Component.onCompleted: {
        startMs = Date.now();
        console.log("[PlaybackTest] START source=" + videoLayer.source
                    + " size=" + width + "x" + height
                    + " fit=" + videoLayer.fit
                    + " paused=" + videoLayer.paused);
        scheduleNextStep();
    }
}
