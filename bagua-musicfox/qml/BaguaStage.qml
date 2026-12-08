import QtQuick 2.6
import QtQuick.Particles 2.0

// 太虚八卦盘播放页 — 高度还原 bagua.png 视觉风格
// 保留三条线跳动 + PulseLevels 气息驱动
Item {
    id: root
    width: 400; height: 800

    // 外部接口
    property alias currentSong: songInfo.song
    property bool playing: false
    property int volume: 80
    property real lowLevel: 0.0
    property real midLevel: 0.0
    property real highLevel: 0.0
    property real progress: 0.0          // 0..1
    property string positionText: "00:00"
    property string durationText: "00:00"

    signal prevClicked()
    signal nextClicked()
    signal playPauseClicked()
    signal shuffleClicked()
    signal repeatClicked()
    signal seekRequested(real ratio)

    // 内部状态
    property real energy: playing ? (0.3 + Math.min(volume,100)/100.0 * 0.6) : 0.05
    property real pulse: 0.0
    property real phase: 0.0

    // 八卦数据（顺时针：离、坤、兑、乾、坎、艮、震、巽）
    property var trigrams: [
        {name: "离", symbol: "☲", nature: "火"},
        {name: "坤", symbol: "☷", nature: "地"},
        {name: "兑", symbol: "☱", nature: "泽"},
        {name: "乾", symbol: "☰", nature: "天"},
        {name: "坎", symbol: "☵", nature: "水"},
        {name: "艮", symbol: "☶", nature: "山"},
        {name: "震", symbol: "☳", nature: "雷"},
        {name: "巽", symbol: "☴", nature: "风"}
    ]

    // ========== 背景层 ==========
    Image {
        anchors.fill: parent
        source: "qrc:/qml/bg-nebula.svg"
        fillMode: Image.PreserveAspectCrop
        opacity: 0.9
    }

    // 星云烟动态层
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        opacity: 0.3 + root.energy * 0.2
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.2; height: width
            radius: width / 2
            color: "#0a3a5a"
            opacity: 0.15 + root.lowLevel * 0.1
            scale: 1.0 + root.lowLevel * 0.1
            Behavior on scale { NumberAnimation { duration: 150 } }
        }
    }

    // 粒子浮动（气息）- 使用系统默认粒子，避免外部资源依赖
    ParticleSystem {
        id: particles
        anchors.fill: parent
        running: root.playing

        ImageParticle {
            color: "#4fc3f7"
            alpha: 0.6 + root.highLevel * 0.4
        }

        Emitter {
            anchors.centerIn: parent
            width: parent.width * 0.8; height: width
            emitRate: 8 + root.midLevel * 25
            lifeSpan: 3000
            size: 2 + root.highLevel * 4
            sizeVariation: 2
            velocity: AngleDirection {
                angle: 90
                angleVariation: 360
                magnitude: 20 + root.energy * 40
                magnitudeVariation: 10
            }
            acceleration: PointDirection { y: -5 }
        }
    }

    // ========== 主内容列 ==========
    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        // 顶部标题
        Item {
            width: parent.width; height: 60
            Text {
                anchors.centerIn: parent
                text: "太虚吟"
                font.pixelSize: 42
                font.bold: true
                color: "#e8f4ff"
                style: Text.Outline
                styleColor: "#4fc3f7"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.children[0].bottom
                anchors.topMargin: 4
                text: "T À I   X Ū   Y Í N"
                font.pixelSize: 14
                color: "#a8d4f0"
                opacity: 0.8
            }
        }

        // ========== 八卦盘区域 ==========
        Item {
            id: dialArea
            width: parent.width; height: width
            property real dialSize: Math.min(width, height)
            property real centerX: width / 2
            property real centerY: height / 2

            // 外发光环（呼吸）
            Repeater {
                model: 3
                Rectangle {
                    anchors.centerIn: parent
                    width: dialArea.dialSize * (0.95 - index * 0.08)
                    height: width; radius: width / 2
                    color: "transparent"
                    border.color: "#4fc3f7"
                    border.width: 1 + index * 0.5
                    opacity: (0.3 - index * 0.08) + root.energy * 0.2
                    scale: 1.0 + Math.sin(root.phase + index * 0.5) * 0.02 * root.energy
                }
            }

            // 刻度环
            Repeater {
                model: 72
                Rectangle {
                    property real ang: index * 5 * Math.PI / 180
                    property bool major: index % 6 === 0
                    width: major ? 2 : 1
                    height: major ? 12 : 6
                    color: "#4fc3f7"
                    opacity: major ? 0.8 : 0.3
                    x: dialArea.centerX + (dialArea.dialSize * 0.46) * Math.cos(ang) - width / 2
                    y: dialArea.centerY + (dialArea.dialSize * 0.46) * Math.sin(ang) - height / 2
                    rotation: index * 5 + 90
                }
            }

            // 八卦符号（8方位）
            Repeater {
                model: 8
                Item {
                    property real ang: (-90 + index * 45) * Math.PI / 180
                    property real radius: dialArea.dialSize * 0.38
                    x: dialArea.centerX + radius * Math.cos(ang) - 30
                    y: dialArea.centerY + radius * Math.sin(ang) - 30
                    width: 60; height: 60

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.trigrams[index].symbol
                            font.pixelSize: 28
                            color: "#4fc3f7"
                            opacity: 0.7 + root.energy * 0.3
                            scale: 1.0 + root.midLevel * 0.2
                            Behavior on scale { NumberAnimation { duration: 100 } }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.trigrams[index].name
                            font.pixelSize: 14
                            color: "#a8d4f0"
                        }
                    }
                }
            }

            // 太极球（居中，带光晕脉冲）
            Item {
                anchors.centerIn: parent
                width: dialArea.dialSize * 0.45; height: width

                // 外光晕（随低频呼吸）
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * (1.3 + root.lowLevel * 0.2)
                    height: width; radius: width / 2
                    color: "#00bfff"
                    opacity: 0.1 + root.lowLevel * 0.15
                    scale: 1.0 + root.lowLevel * 0.1
                    Behavior on scale { NumberAnimation { duration: 150 } }
                }

                // 太极图
                Image {
                    anchors.fill: parent
                    source: "qrc:/qml/taiji.svg"
                    fillMode: Image.PreserveAspectFit
                    rotation: root.playing ? root.phase * 10 : 0
                    opacity: 0.9 + root.energy * 0.1
                }

                // 能量环（高频旋转）
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 1.15; height: width
                    radius: width / 2
                    color: "transparent"
                    border.color: "#00bfff"
                    border.width: 2
                    opacity: 0.4 + root.highLevel * 0.4
                    rotation: root.phase * 30
                    scale: 1.0 + root.highLevel * 0.15
                }
            }

            // 中心点
            Rectangle {
                anchors.centerIn: parent
                width: 6; height: 6; radius: 3
                color: "#ffffff"
                opacity: 0.8 + root.energy * 0.2
            }
        }

        // ========== 诗句 ==========
        Column {
            width: parent.width; spacing: 8
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "太虚渺渺 道化自然"
                font.pixelSize: 18
                color: "#a8d4f0"
                opacity: 0.7 + root.energy * 0.2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "一气周流 阴阳自转"
                font.pixelSize: 22
                font.bold: true
                color: "#e8f4ff"
                opacity: 0.8 + root.energy * 0.2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "心若太虚 万象皆闲"
                font.pixelSize: 18
                color: "#a8d4f0"
                opacity: 0.7 + root.energy * 0.2
            }
        }

        // ========== 歌曲信息 ==========
        Item {
            id: songInfo
            property var song: ({})
            width: parent.width; height: 50
            Column {
                anchors.centerIn: parent
                spacing: 4
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: songInfo.song.name || "太虚吟"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#e8f4ff"
                    elide: Text.ElideRight
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: songInfo.song.artists || "道化自然"
                    font.pixelSize: 14
                    color: "#a8d4f0"
                    elide: Text.ElideRight
                }
            }
        }

        // ========== 进度条 ==========
        Item {
            width: parent.width; height: 30
            Row {
                anchors.fill: parent
                spacing: 10
                Text {
                    text: root.positionText
                    font.pixelSize: 12
                    color: "#a8d4f0"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    width: parent.width - 100; height: 4
                    radius: 2
                    color: "#1a3a5a"
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        width: parent.width * root.progress
                        height: parent.height; radius: 2
                        color: "#4fc3f7"
                    }
                    Rectangle {
                        x: parent.width * root.progress - 6
                        width: 12; height: 12; radius: 6
                        color: "#4fc3f7"
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: 0.8 + root.energy * 0.2
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.seekRequested(mouse.x / width)
                    }
                }
                Text {
                    text: root.durationText
                    font.pixelSize: 12
                    color: "#a8d4f0"
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ========== 控制按钮 ==========
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 30
            height: 60

            // 随机
            Rectangle {
                width: 44; height: 44; radius: 22
                color: "transparent"
                border.color: "#4fc3f7"; border.width: 1
                opacity: 0.6 + root.energy * 0.2
                Text {
                    anchors.centerIn: parent
                    text: "⤨"
                    font.pixelSize: 20
                    color: "#4fc3f7"
                }
                MouseArea { anchors.fill: parent; onClicked: root.shuffleClicked() }
            }

            // 上一首
            Rectangle {
                width: 50; height: 50; radius: 25
                color: "transparent"
                border.color: "#4fc3f7"; border.width: 1
                opacity: 0.7 + root.energy * 0.2
                Text {
                    anchors.centerIn: parent
                    text: "◀◀"
                    font.pixelSize: 18
                    color: "#4fc3f7"
                }
                MouseArea { anchors.fill: parent; onClicked: root.prevClicked() }
            }

            // 播放/暂停（大按钮，发光）
            Rectangle {
                width: 64; height: 64; radius: 32
                color: "#0a2a4a"
                border.color: "#00bfff"; border.width: 2
                opacity: 0.9
                scale: 1.0 + root.energy * 0.05
                Behavior on scale { NumberAnimation { duration: 100 } }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 1.2; height: width
                    radius: width / 2
                    color: "#00bfff"
                    opacity: 0.1 + root.lowLevel * 0.1
                    z: -1
                }
                Text {
                    anchors.centerIn: parent
                    text: root.playing ? "⏸" : "▶"
                    font.pixelSize: 28
                    color: "#e8f4ff"
                }
                MouseArea { anchors.fill: parent; onClicked: root.playPauseClicked() }
            }

            // 下一首
            Rectangle {
                width: 50; height: 50; radius: 25
                color: "transparent"
                border.color: "#4fc3f7"; border.width: 1
                opacity: 0.7 + root.energy * 0.2
                Text {
                    anchors.centerIn: parent
                    text: "▶▶"
                    font.pixelSize: 18
                    color: "#4fc3f7"
                }
                MouseArea { anchors.fill: parent; onClicked: root.nextClicked() }
            }

            // 循环
            Rectangle {
                width: 44; height: 44; radius: 22
                color: "transparent"
                border.color: "#4fc3f7"; border.width: 1
                opacity: 0.6 + root.energy * 0.2
                Text {
                    anchors.centerIn: parent
                    text: "↻"
                    font.pixelSize: 20
                    color: "#4fc3f7"
                }
                MouseArea { anchors.fill: parent; onClicked: root.repeatClicked() }
            }
        }

        // ========== 波形可视化（保留三条线） ==========
        Item {
            width: parent.width; height: 60
            SpectrumBars {
                anchors.fill: parent
                playing: root.playing
                volume: root.volume
                accentColor: "#4fc3f7"
                lineLength: parent.width
            }
        }
    }

    // ========== 动画驱动 ==========
    Timer {
        interval: 35; repeat: true; running: true
        onTriggered: {
            root.phase += 0.05
            root.pulse = 0.85 * root.pulse + 0.15 * Math.sin(Date.now() / 1000 * 2.5)
        }
    }
}
