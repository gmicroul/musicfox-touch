import QtQuick 2.6
import Sailfish.Silica 1.0
import ai.songplayer 1.0

ApplicationWindow {
    id: app
    visible: true
    allowedOrientations: Orientation.All

    property real s: height > 0 ? height / 960.0 : 1.0
    property var lyricLines: []
    property int lyricEvery: 8
    property int currentSongIndex: -1
    property string currentSongTitle: ""

    function fmtTime(sec) {
        if (!sec || sec < 0) return "00:00"
        var m = Math.floor(sec / 60)
        var s = Math.floor(sec % 60)
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function lyricsForSong(title) {
        if (title === "生瓜蛋子") {
            return [
                { "time": 17.00, "text": "街边的风吹过我的摊子" },
                { "time": 20.65, "text": "夕阳照着一车的瓜子" },
                { "time": 24.30, "text": "你走过来问了一句" },
                { "time": 27.95, "text": "老板你这瓜保熟吗" },
                { "time": 31.60, "text": "我笑着擦了擦手上的汗" },
                { "time": 35.25, "text": "看着你那怀疑的眼神" },
                { "time": 38.90, "text": "你这话说的有点意思" },
                { "time": 42.55, "text": "我还能卖你生瓜蛋子" },
                { "time": 46.20, "text": "我还能卖你生瓜蛋子吗" },
                { "time": 49.85, "text": "我守着这摊子多少个春夏" },
                { "time": 53.50, "text": "从地里到你手里" },
                { "time": 57.15, "text": "每一步都不掺假" },
                { "time": 60.80, "text": "我还能卖你生瓜蛋子吗" },
                { "time": 64.45, "text": "我靠的就是这点良心啊" },
                { "time": 68.10, "text": "这年头人心复杂" },
                { "time": 71.75, "text": "可我的瓜它不说假话" }
            ]
        }
        var lines = []
        for (var i = 0; i < 30; i++)
            lines.push({ "time": i * lyricEvery, "text": title })
        return lines
    }

    function currentLyricIndex(position) {
        var result = -1
        for (var i = 0; i < lyricLines.length; i++) {
            if (position >= lyricLines[i].time)
                result = i
            else
                break
        }
        return result
    }

    function loadSong(index) {
        if (index < 0 || index >= songs.length)
            return
        currentSongIndex = index
        currentSongTitle = String(songs[index].title)
        lyricLines = lyricsForSong(currentSongTitle)
        console.log("AI八圭卜 loading: " + songs[index].path)
        mpv.loadFile(String(songs[index].url))
    }

    function playPrevious() {
        if (songs.length === 0)
            return
        loadSong((currentSongIndex - 1 + songs.length) % songs.length)
    }

    function playNext() {
        if (songs.length === 0)
            return
        loadSong((currentSongIndex + 1) % songs.length)
    }

    MpvController { id: mpv }
    PulseLevels { id: pulseLevels }

    cover: Component {
        CoverBackground {
            Label {
                anchors.centerIn: parent
                width: parent.width - 24
                text: app.currentSongTitle
                color: "white"
                font.pixelSize: Theme.fontSizeMedium
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2
                truncationMode: TruncationMode.Fade
            }
            CoverActionList {
                CoverAction {
                    iconSource: mpv.isPaused ? "image://theme/icon-cover-play"
                                            : "image://theme/icon-cover-pause"
                    onTriggered: mpv.togglePause()
                }
            }
        }
    }

    Connections {
        target: mpv
        onEndOfFile: {
            if (songs.length > 1) {
                playNext()
            } else if (mpv.duration > 0) {
                mpv.seek(0)
                mpv.play()
            }
        }
    }

    Component.onCompleted: {
        if (songs.length > 0)
            loadSong(0)
        else
            console.log("AI八圭卜: audio directory is empty")
    }

    FrostedBackground {}

    Item {
        id: replicaView
        anchors.fill: parent
        clip: true

        property bool showQueue: false
        property bool showVol: false
        property bool showMode: false
        property real topBarH: Math.max(0, (height - replicaBg.height) / 2)
        property real bottomBarH: Math.max(0, (height - replicaBg.height) / 2)

        Rectangle { anchors.fill: parent; color: "#000000" }

        Image {
            id: replicaBg
            property real iw: 1080
            property real ih: 1807
            width: parent.width
            height: width * ih / iw
            anchors.centerIn: parent
            source: "trigram-recolored2.png"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true

            Image {
                id: taijiDisc
                property real rr: 0.2315 * replicaBg.width + 2
                x: 0.5 * replicaBg.width - width / 2
                y: 0.4804 * replicaBg.height - height / 2
                width: rr * 2; height: width
                source: "taiji-disc.png"
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: true
                transformOrigin: Item.Center
                NumberAnimation on rotation {
                    from: 0; to: 360
                    loops: Animation.Infinite
                    duration: 16000
                    running: !mpv.isPaused
                }
            }

            // ---- rhythm overlay: 40 trigram bars glow with the music ----
            Canvas {
                id: rhythmOverlay
                anchors.fill: parent
                renderTarget: Canvas.Image
                property var bars: [
    [0.5324, 0.2355, 0.0492, 4.1, 0, 2],
    [0.5324, 0.2482, 0.0492, 4.3, 0, 2],
    [0.6847, 0.2734, 0.0501, 28.1, 0, 2],
    [0.6958, 0.2620, 0.0506, 28.2, 0, 2],
    [0.7074, 0.2510, 0.0514, 28.4, 0, 2],
    [0.7546, 0.2673, 0.0519, 35.7, 1, 2],
    [0.7431, 0.2784, 0.0511, 35.9, 1, 2],
    [0.7315, 0.2894, 0.0504, 36.1, 1, 2],
    [0.8356, 0.3486, 0.0483, 57.3, 1, 1],
    [0.8569, 0.3417, 0.0491, 57.6, 2, 1],
    [0.8829, 0.3691, 0.0483, 64.8, 2, 1],
    [0.8620, 0.3755, 0.0485, 64.9, 2, 1],
    [0.8620, 0.5802, 0.0470, 116.0, 2, 1],
    [0.8829, 0.5872, 0.0483, 116.1, 2, 1],
    [0.8569, 0.6134, 0.0491, 123.1, 3, 1],
    [0.8361, 0.6068, 0.0496, 123.4, 3, 1],
    [0.7356, 0.6688, 0.0502, 144.3, 3, 0],
    [0.7481, 0.6804, 0.0509, 144.5, 3, 0],
    [0.7023, 0.6967, 0.0496, 151.7, 4, 0],
    [0.6903, 0.6851, 0.0496, 151.9, 4, 0],
    [0.3148, 0.6848, 0.0498, 208.4, 4, 0],
    [0.3028, 0.6967, 0.0504, 208.5, 4, 0],
    [0.2565, 0.6804, 0.0509, 215.9, 4, 0],
    [0.2690, 0.6691, 0.0496, 216.0, 5, 0],
    [0.1676, 0.6071, 0.0504, 236.9, 5, 1],
    [0.1468, 0.6140, 0.0491, 237.1, 5, 1],
    [0.1213, 0.5872, 0.0478, 244.0, 5, 1],
    [0.1421, 0.5805, 0.0473, 244.2, 6, 1],
    [0.1440, 0.3758, 0.0483, 295.0, 6, 1],
    [0.1227, 0.3688, 0.0491, 295.2, 6, 1],
    [0.1491, 0.3417, 0.0496, 302.3, 6, 1],
    [0.1704, 0.3486, 0.0489, 302.6, 6, 1],
    [0.2741, 0.2900, 0.0504, 323.6, 7, 2],
    [0.2625, 0.2786, 0.0517, 323.8, 7, 2],
    [0.2509, 0.2678, 0.0519, 324.0, 7, 2],
    [0.2991, 0.2512, 0.0519, 331.4, 7, 2],
    [0.3102, 0.2620, 0.0514, 331.6, 8, 2],
    [0.3208, 0.2737, 0.0506, 331.6, 8, 2],
    [0.4727, 0.2482, 0.0501, 355.3, 8, 2],
    [0.4727, 0.2355, 0.0501, 355.6, 8, 2],

                ]
                function bandLevel(b) {
                    return b === 0 ? pulseLevels.lowLevel
                         : (b === 1 ? pulseLevels.midLevel : pulseLevels.highLevel)
                }
                onPaint: {
                    var ctx = getContext("2d")
                    var w = width, h = height
                    ctx.clearRect(0, 0, w, h)
                    ctx.lineCap = "round"
                    ctx.lineWidth = Math.max(3, w * 0.013)
                    for (var i = 0; i < bars.length; i++) {
                        var b = bars[i]
                        var v = bandLevel(b[5])
                        if (v < 0.03) continue
                        var a = b[3] * Math.PI / 180
                        var hl = b[2] * w * 0.5
                        var cx = b[0] * w, cy = b[1] * h
                        var dx = Math.cos(a) * hl, dy = Math.sin(a) * hl
                        var r = Math.round(27 + v * 228)
                        var g = Math.round(111 + v * 137)
                        var bl = Math.round(125 + v * 99)
                        ctx.strokeStyle = "rgba(" + r + "," + g + "," + bl + "," + v.toFixed(2) + ")"
                        ctx.beginPath()
                        ctx.moveTo(cx - dx, cy - dy)
                        ctx.lineTo(cx + dx, cy + dy)
                        ctx.stroke()
                    }
                }
            }
            Connections {
                target: pulseLevels
                onLevelsChanged: rhythmOverlay.requestPaint()
            }

            // ---- top branding + song info ----
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: replicaView.topBarH > 20
                   ? (-replicaView.topBarH + (replicaView.topBarH - paintedHeight) / 2)
                   : 0.026 * parent.height
                width: 0.80 * parent.width
                text: "AI八圭卜"
                font.pixelSize: replicaView.topBarH > 20
                                ? Math.min(parent.width * 0.075, replicaView.topBarH * 0.62)
                                : parent.width * 0.075
                font.bold: true
                color: "#f0d488"
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight; maximumLineCount: 1
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0.066 * parent.height
                width: 0.70 * parent.width
                text: app.currentSongTitle
                font.pixelSize: parent.width * 0.068; font.bold: true
                color: "#f0d488"
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight; maximumLineCount: 1
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0.066 * parent.height + parent.width * 0.068 * 1.15
                width: 0.70 * parent.width
                text: "本地单曲"
                font.pixelSize: parent.width * 0.048
                color: "#b9c6d4"
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight; maximumLineCount: 1
            }

            // ---- top buttons: back / lyrics menu (decoration only) ----
            Item {
                x: 0.077 * parent.width - width / 2
                y: 0.050 * parent.height - height / 2
                width: 0.10 * parent.width; height: width
                MouseArea { anchors.fill: parent }
            }
            Item {
                x: 0.921 * parent.width - width / 2
                y: 0.050 * parent.height - height / 2
                width: 0.10 * parent.width; height: width
                MouseArea { anchors.fill: parent }
            }

            // ---- prev / next ----
            Item {
                x: 0.1037 * parent.width - width / 2
                y: 0.4483 * parent.height - height / 2
                width: 0.13 * parent.width; height: width
                z: 5
                MouseArea { anchors.fill: parent; onClicked: app.playPrevious() }
            }
            Item {
                x: 0.8963 * parent.width - width / 2
                y: 0.4505 * parent.height - height / 2
                width: 0.13 * parent.width; height: width
                z: 5
                MouseArea { anchors.fill: parent; onClicked: app.playNext() }
            }

            // ---- pause button ----
            Rectangle {
                id: rpPauseBtn
                x: 0.5 * parent.width - width / 2
                y: 0.1793 * parent.height - height / 2
                width: 0.104 * parent.width; height: width
                radius: width / 2
                color: "#ff000000"
                border.color: "#e3b959"; border.width: 2
                Text {
                    anchors.centerIn: parent
                    text: mpv.isPaused ? "▶" : "⏸"
                    font.pixelSize: parent.width * 0.45
                    color: "#e3b959"
                }
                MouseArea { anchors.fill: parent; onClicked: mpv.togglePause() }
            }

            // ---- volume hotspot + popup slider (kept functional) ----
            Item {
                x: 0.1926 * parent.width - width / 2
                y: 0.8489 * parent.height - height / 2
                width: 0.15 * parent.width; height: width
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        replicaView.showVol = !replicaView.showVol
                        volHideTimer.restart()
                    }
                }
            }
            Rectangle {
                id: volPopup
                visible: replicaView.showVol
                x: 0.0226 * replicaBg.width
                y: 0.779 * replicaBg.height
                width: 0.34 * replicaBg.width; height: 0.062 * replicaBg.height
                radius: 8 * app.s
                color: "#e6000000"
                border.color: "#e3b959"; border.width: 1
                Text {
                    id: volPopLabel
                    anchors.left: parent.left; anchors.leftMargin: 8 * app.s
                    anchors.verticalCenter: parent.verticalCenter
                    text: "音量"; font.pixelSize: 12 * app.s; color: "#e3b959"
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 8 * app.s
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(mpv.volume); font.pixelSize: 12 * app.s; color: "#e3b959"
                }
                Rectangle {
                    id: volPopBar
                    anchors.left: volPopLabel.right; anchors.leftMargin: 8 * app.s
                    anchors.right: parent.right; anchors.rightMargin: 40 * app.s
                    anchors.verticalCenter: parent.verticalCenter
                    height: 6 * app.s; radius: 3; color: "#55ffffff"
                    Rectangle {
                        width: parent.width * (mpv.volume / 150.0)
                        height: parent.height; radius: 3; color: "#e3b959"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onPositionChanged: {
                            if (pressed) {
                                var pct = Math.max(0, Math.min(1, mouse.x / width))
                                mpv.setVolume(Math.round(pct * 150))
                                volHideTimer.restart()
                            }
                        }
                        onClicked: {
                            var pct = Math.max(0, Math.min(1, mouse.x / width))
                            mpv.setVolume(Math.round(pct * 150))
                            volHideTimer.restart()
                        }
                    }
                }
            }
            Timer {
                id: volHideTimer
                interval: 4000; repeat: false
                onTriggered: replicaView.showVol = false
            }

            // ---- cycle mode hotspot (decoration, always 单曲循环) ----
            Item {
                x: 0.5 * parent.width - width / 2
                y: 0.8666 * parent.height - height / 2
                width: 0.15 * parent.width; height: width
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        replicaView.showMode = true
                        modeHideTimer.restart()
                    }
                }
            }
            Rectangle {
                visible: replicaView.showMode
                x: 0.5 * parent.width - width / 2
                y: 0.788 * parent.height
                width: modeHintText.paintedWidth + 32 * app.s
                height: 30 * app.s
                radius: 8 * app.s
                color: "#e6000000"
                border.color: "#e3b959"; border.width: 1
                Text {
                    id: modeHintText
                    anchors.centerIn: parent
                    text: "单曲循环"
                    font.pixelSize: 14 * app.s; color: "#f0d488"
                }
            }
            Timer {
                id: modeHideTimer
                interval: 2000; repeat: false
                onTriggered: replicaView.showMode = false
            }

            // ---- favorite overlay (decoration) ----
            Text {
                x: 0.8056 * parent.width - width / 2
                y: 0.8451 * parent.height - height / 2
                width: 0.10 * parent.width; height: width
                text: "♡"
                font.pixelSize: parent.width * 0.060
                color: "#8a6d2f"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Item {
                x: 0.8056 * parent.width - width / 2
                y: 0.8511 * parent.height - height / 2
                width: 0.15 * parent.width; height: width
                MouseArea { anchors.fill: parent }
            }

            // ---- circular progress ring around the dial + traveling knob ----
            Canvas {
                id: progressArc
                anchors.fill: parent
                renderTarget: Canvas.Image
                onPaint: {
                    var ctx = getContext("2d")
                    var w = width, h = height
                    var cx = 0.5 * w, cy = 0.4804 * h, r = 0.2315 * w + 2
                    var a0 = 117.8 * Math.PI / 180
                    var full = 2 * Math.PI
                    var p = mpv.duration > 0
                        ? Math.max(0, Math.min(1, mpv.position / mpv.duration)) : 0
                    ctx.clearRect(0, 0, w, h)
                    ctx.lineCap = "round"
                    ctx.strokeStyle = "#5a4a22"
                    ctx.lineWidth = Math.max(2, w * 0.006)
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, 0, full)
                    ctx.stroke()
                    if (p > 0.003) {
                        ctx.strokeStyle = "#e3b959"
                        ctx.lineWidth = Math.max(2, w * 0.008)
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, a0, a0 - p * full, true)
                        ctx.stroke()
                    }
                    var a = a0 - p * full
                    ctx.fillStyle = "#f0d488"
                    ctx.beginPath()
                    ctx.arc(cx + r * Math.cos(a), cy + r * Math.sin(a),
                            Math.max(3, w * 0.014), 0, Math.PI * 2)
                    ctx.fill()
                }
            }
            Connections {
                target: mpv
                onPositionChanged: progressArc.requestPaint()
                onDurationChanged: progressArc.requestPaint()
            }
            MouseArea {
                id: arcScrub
                x: 0; width: parent.width
                y: 0.30 * parent.height; height: 0.45 * parent.height
                z: 4
                enabled: !replicaView.showQueue
                function seekAt(mx, my) {
                    var px = mx + arcScrub.x
                    var py = my + arcScrub.y
                    var cx = 0.5 * parent.width
                    var cy = 0.4804 * parent.height
                    var r = 0.2315 * parent.width + 2
                    var dx = px - cx, dy = py - cy
                    if (Math.abs(Math.sqrt(dx * dx + dy * dy) - r) > parent.width * 0.09) return
                    var deg = Math.atan2(dy, dx) * 180 / Math.PI
                    if (deg < 0) deg += 360
                    var d = (117.8 - deg) % 360
                    if (d < 0) d += 360
                    var p = d / 360
                    if (mpv.duration > 0) mpv.seek(p * mpv.duration)
                }
                onPressed: seekAt(mouse.x, mouse.y)
                onClicked: seekAt(mouse.x, mouse.y)
                onPositionChanged: { if (pressed) seekAt(mouse.x, mouse.y) }
            }

            // ---- time ----
            Rectangle {
                x: 0.35 * parent.width
                y: replicaView.bottomBarH > 20 ? 0.912 * parent.height : 0.722 * parent.height + 75
                width: 0.30 * parent.width; height: 0.030 * parent.height
                color: "#000000"
            }
            Text {
                x: 0.35 * parent.width
                y: replicaView.bottomBarH > 20 ? 0.912 * parent.height : 0.722 * parent.height + 75
                width: 0.30 * parent.width; height: 0.030 * parent.height
                text: app.fmtTime(mpv.position) + " / " + app.fmtTime(mpv.duration)
                font.pixelSize: parent.width * 0.026; color: "#e8e4d8"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }

            // ---- queue row ----
            Text {
                x: replicaView.bottomBarH > 20 ? 0.06 * parent.width : 0.70 * parent.width
                y: replicaView.bottomBarH > 20 ? 0.948 * parent.height : 0.150 * parent.height
                width: replicaView.bottomBarH > 20 ? 0.34 * parent.width : 0.26 * parent.width
                height: 0.030 * parent.height
                text: "播放队列 (" + songs.length + ") >"
                font.pixelSize: parent.width * 0.039; color: "#e3b959"
                horizontalAlignment: replicaView.bottomBarH > 20 ? Text.AlignLeft : Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight; maximumLineCount: 1
            }
            Item {
                x: replicaView.bottomBarH > 20 ? 0.06 * parent.width : 0.70 * parent.width
                y: replicaView.bottomBarH > 20 ? 0.948 * parent.height : 0.150 * parent.height
                width: replicaView.bottomBarH > 20 ? 0.34 * parent.width : 0.26 * parent.width
                height: 0.030 * parent.height
                MouseArea { anchors.fill: parent; onClicked: replicaView.showQueue = true }
            }
            Text {
                x: replicaView.bottomBarH > 20 ? 0.60 * parent.width : 0.04 * parent.width
                y: replicaView.bottomBarH > 20 ? 0.948 * parent.height : 0.150 * parent.height
                width: replicaView.bottomBarH > 20 ? 0.34 * parent.width : 0.26 * parent.width
                height: 0.030 * parent.height
                text: "♪ 共 " + songs.length + " 首"
                font.pixelSize: parent.width * 0.039
                color: replicaView.bottomBarH > 20 ? "#b9c6d4" : "#8a6d2f"
                horizontalAlignment: replicaView.bottomBarH > 20 ? Text.AlignRight : Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight; maximumLineCount: 1
            }

            // ---- KTV lyrics (single line repeated, keeps scrolling) ----
            KtvLyrics {
                id: singleKtv
                x: 0.04 * parent.width
                y: replicaView.bottomBarH > 20
                   ? parent.height + (replicaView.bottomBarH - height) / 2
                   : 0.880 * parent.height
                width: 0.92 * parent.width
                height: replicaView.bottomBarH > 20
                        ? Math.min(0.108 * parent.height, replicaView.bottomBarH * 0.95)
                        : 0.108 * parent.height
                compact: true
                showHint: false
                accent: "#e3b959"
                lines: app.lyricLines
                currentLine: app.currentLyricIndex(mpv.position)
                position: mpv.position
                duration: mpv.duration
                playing: !mpv.isPaused
            }

            // ---- queue overlay panel ----
            Item {
                id: queuePanel
                anchors.fill: parent
                visible: replicaView.showQueue
                z: 10
                // Full-screen catcher: swallow all presses/drags so the
                // underlying dial scrub (arcScrub) never sees them.
                MouseArea { anchors.fill: parent }
                Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.94 }
                Text {
                    x: 0.06 * parent.width; y: 0.05 * parent.height
                    text: "播放队列 (" + songs.length + ")"
                    font.pixelSize: parent.width * 0.042; font.bold: true
                    color: "#f0d488"
                }
                Item {
                    x: parent.width - width - 0.06 * parent.width
                    y: 0.045 * parent.height
                    width: 0.20 * parent.width; height: 0.045 * parent.height
                    Rectangle {
                        anchors.fill: parent; radius: 6 * app.s
                        color: "transparent"
                        border.color: "#e3b959"; border.width: 1
                    }
                    Text {
                        anchors.centerIn: parent
                        text: "关闭"
                        font.pixelSize: parent.width * 0.16; color: "#e3b959"
                    }
                    MouseArea { anchors.fill: parent; onClicked: replicaView.showQueue = false }
                }
                ListView {
                    id: songList
                    x: 0.06 * parent.width; y: 0.11 * parent.height
                    width: 0.88 * parent.width
                    height: Math.min(count * 44 * app.s, parent.height * 0.78)
                    clip: true
                    model: songs
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Rectangle {
                        width: songList.width
                        height: 44 * app.s
                        color: index === app.currentSongIndex ? "#2a3a4a" : "#14ffffff"
                        radius: 6
                        border.color: index === app.currentSongIndex ? "#e3b959" : "transparent"
                        border.width: 1
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 8 * app.s
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 16 * app.s
                            text: (index + 1) + ". " + (modelData && modelData.title ? modelData.title : "")
                            font.pixelSize: 15 * app.s
                            color: index === app.currentSongIndex ? "#f0d488" : "#ffffff"
                            elide: Text.ElideRight; maximumLineCount: 1
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                app.loadSong(index)
                                replicaView.showQueue = false
                            }
                        }
                    }
                }
            }
        }
    }
}
