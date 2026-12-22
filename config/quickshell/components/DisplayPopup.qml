import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: dispWin

    property var targetScreen: null
    property bool shown: false

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || slideAnim.running)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-display-popup"

    // Click anywhere outside closes immediately
    MouseArea {
        anchors.fill: parent
        enabled: dispWin.shown
        onClicked: dispWin.closeRequested()
    }

    Rectangle {
        id: card
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 6
            rightMargin: 12
        }
        width: 360
        height: contentCol.implicitHeight + 28
        radius: 14
        clip: true
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        opacity: dispWin.shown ? 1.0 : 0.0
        transform: Translate {
            y: dispWin.shown ? 0 : -10
            Behavior on y {
                NumberAnimation { id: slideAnim; duration: 160; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
        }

        // Absorb clicks inside card
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 14
            }
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "󰍹"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                }

                Text {
                    text: "PANTALLAS · BRILLO Y FILTRO"
                    color: Theme.ink
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: 52
                    implicitHeight: 22
                    radius: 6
                    color: resetMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "Reset"
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: resetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemService.resetDisplaysLive()
                    }
                }
            }

            // Per-monitor cards (Left LG, Center ASUS 4K, Right AOC)
            Repeater {
                model: SystemService.displays

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: monCol.implicitHeight + 18
                    radius: 10
                    color: Theme.surface
                    border.width: 1
                    border.color: modelData.role === "primary" ? Theme.borderActive : Theme.border

                    ColumnLayout {
                        id: monCol
                        anchors {
                            fill: parent
                            margins: 9
                        }
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: modelData.label
                                color: Theme.ink
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.name
                                color: Theme.inkDim
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }

                        // Brightness slider (15%..100%) — 120 Hz instant live drag
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "󰃠"
                                color: Theme.accentSoft
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }

                            Rectangle {
                                id: bTrack
                                Layout.fillWidth: true
                                height: 14
                                radius: 7
                                color: Theme.surfaceAlt

                                Rectangle {
                                    height: parent.height
                                    radius: 7
                                    width: Math.max(14, parent.width * ((modelData.brightness - 15) / 85.0))
                                    color: Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function applyX(mx) {
                                        const frac = Math.max(0, Math.min(1, mx / bTrack.width));
                                        const val = Math.round(15 + frac * 85);
                                        SystemService.setDisplayLive(modelData.role, val, modelData.warmth);
                                    }
                                    onPressed: mouse => applyX(mouse.x)
                                    onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                                    onWheel: wheel => {
                                        const d = wheel.angleDelta.y > 0 ? 5 : -5;
                                        SystemService.setDisplayLive(modelData.role, modelData.brightness + d, modelData.warmth);
                                    }
                                }
                            }

                            Text {
                                Layout.preferredWidth: 34
                                horizontalAlignment: Text.AlignRight
                                text: modelData.brightness + "%"
                                color: Theme.ink
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }

                        // Warm / Night Filter slider (0%..100%) — 120 Hz instant live drag
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "󰖔"
                                color: Theme.inkMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }

                            Rectangle {
                                id: wTrack
                                Layout.fillWidth: true
                                height: 14
                                radius: 7
                                color: Theme.surfaceAlt

                                Rectangle {
                                    height: parent.height
                                    radius: 7
                                    width: Math.max(modelData.warmth > 0 ? 14 : 0, parent.width * (modelData.warmth / 100.0))
                                    color: Theme.warn
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function applyX(mx) {
                                        const frac = Math.max(0, Math.min(1, mx / wTrack.width));
                                        const val = Math.round(frac * 100);
                                        SystemService.setDisplayLive(modelData.role, modelData.brightness, val);
                                    }
                                    onPressed: mouse => applyX(mouse.x)
                                    onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                                    onWheel: wheel => {
                                        const d = wheel.angleDelta.y > 0 ? 5 : -5;
                                        SystemService.setDisplayLive(modelData.role, modelData.brightness, modelData.warmth + d);
                                    }
                                }
                            }

                            Text {
                                Layout.preferredWidth: 34
                                horizontalAlignment: Text.AlignRight
                                text: modelData.warmth + "%"
                                color: Theme.inkMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }
    }
}
