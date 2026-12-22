import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import ".."

PanelWindow {
    id: bar

    property var targetScreen: null
    property bool clankerOpen: false
    property bool calendarOpen: false
    property bool powerOpen: false

    signal clankerRequested()
    signal calendarRequested()
    signal powerRequested()

    screen: targetScreen
    visible: targetScreen !== null

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 36
    exclusiveZone: 36
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "cachyos-oled-bar"

    // Flat pure OLED bar surface (strictly NO notch) + 1px theme-accented bottom border
    Rectangle {
        id: barBg
        anchors.fill: parent
        color: Theme.bg

        Behavior on color {
            ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        // Crisp 1px bottom hairline
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: Theme.border

            Behavior on color {
                ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }

        // Subtle thin accent highlight bar centered at bottom edge
        Rectangle {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
            }
            width: 112
            height: 1
            color: Theme.accent
            opacity: 0.72

            Behavior on color {
                ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }

        // === LEFT: Theme kanji emblem + Workspaces + Active Window Title ===
        RowLayout {
            id: leftSection
            anchors {
                left: parent.left
                leftMargin: 12
                verticalCenter: parent.verticalCenter
            }
            spacing: 10

            // Minimal kanji badge
            Rectangle {
                implicitWidth: 24
                implicitHeight: 22
                radius: 4
                color: Theme.surfaceAlt
                border.width: 1
                border.color: Theme.border

                Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: Theme.kanji
                    color: Theme.accent
                    font.family: Theme.fontCjk
                    font.pixelSize: 12
                    font.bold: true

                    Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
                }
            }

            Workspaces {}

            // Subtle divider
            Rectangle {
                visible: SystemService.activeWindowTitle.length > 0
                width: 1
                height: 14
                color: Theme.border
            }

            // Active window title
            Text {
                id: winTitle
                visible: text.length > 0
                text: SystemService.activeWindowTitle
                color: Theme.inkMuted
                font.family: Theme.fontSans
                font.pixelSize: 12
                elide: Text.ElideRight
                Layout.maximumWidth: 360

                Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
        }

        // === CENTER: Clock + Date (click toggles compact CalendarPopup) ===
        Rectangle {
            id: clockPill
            anchors.centerIn: parent
            implicitWidth: clockRow.implicitWidth + 20
            implicitHeight: 24
            radius: 5
            color: bar.calendarOpen ? Theme.surfaceHover : (clockMouse.containsMouse ? Theme.surfaceAlt : "transparent")
            border.width: 1
            border.color: bar.calendarOpen ? Theme.accent : (clockMouse.containsMouse ? Theme.border : "transparent")

            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

            property string timeStr: Qt.formatDateTime(new Date(), "HH:mm")
            property string dateStr: Qt.formatDateTime(new Date(), "ddd dd MMM")

            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: {
                    const now = new Date();
                    clockPill.timeStr = Qt.formatDateTime(now, "HH:mm");
                    clockPill.dateStr = Qt.formatDateTime(now, "ddd dd MMM");
                }
            }

            RowLayout {
                id: clockRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: clockPill.timeStr
                    color: Theme.ink
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                }

                Rectangle {
                    width: 3
                    height: 3
                    radius: 2
                    color: Theme.accent
                }

                Text {
                    text: clockPill.dateStr
                    color: Theme.inkMuted
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                }
            }

            MouseArea {
                id: clockMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bar.calendarRequested()
            }
        }

        // === RIGHT: Clanker IA + Audio + Network + SystemTray + Theme + Power ===
        RowLayout {
            id: rightSection
            anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            spacing: 8

            // Clanker IA Pill (Live GPU VRAM/Temp + Tintero state)
            Rectangle {
                id: clankerPill
                implicitWidth: clankerRow.implicitWidth + 16
                implicitHeight: 24
                radius: 5
                color: bar.clankerOpen ? Theme.surfaceHover : (clankerMouse.containsMouse ? Theme.surfaceAlt : Theme.surface)
                border.width: 1
                border.color: bar.clankerOpen ? Theme.accent : Theme.border

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    id: clankerRow
                    anchors.centerIn: parent
                    spacing: 6

                    // Status dot (green if Tintero active, accent if GPU online, dim otherwise)
                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        color: SystemService.tinteroActive
                            ? Theme.ok
                            : (SystemService.gpuAvailable ? Theme.accent : Theme.inkDim)

                        Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }

                    Text {
                        text: {
                            if (!SystemService.gpuAvailable) return "IA";
                            const vramGb = (SystemService.gpuVramUsedMb / 1024).toFixed(1);
                            const tag = SystemService.tinteroActive ? " · AI" : "";
                            return vramGb + "G " + SystemService.gpuTempC + "°C" + tag;
                        }
                        color: Theme.ink
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: clankerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.clankerRequested()
                }
            }

            // Audio Module (scroll = volume, left click = mute, right click = cycle output sink)
            Rectangle {
                id: audioPill
                implicitWidth: audioRow.implicitWidth + 14
                implicitHeight: 24
                radius: 5
                color: audioMouse.containsMouse ? Theme.surfaceAlt : Theme.surface
                border.width: 1
                border.color: audioMouse.containsMouse ? Theme.borderActive : Theme.border

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    id: audioRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: SystemService.audioMuted ? "MUTE" : "VOL"
                        color: SystemService.audioMuted ? Theme.danger : Theme.accentSoft
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                    }

                    Text {
                        text: SystemService.audioAvailable ? (SystemService.audioVolume + "%") : "--"
                        color: SystemService.audioMuted ? Theme.inkMuted : Theme.ink
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: audioMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton) {
                            SystemService.audioCommand("mute");
                        } else {
                            SystemService.audioCommand("cycle");
                        }
                    }
                    onWheel: wheel => {
                        if (wheel.angleDelta.y > 0) {
                            SystemService.audioCommand("up");
                        } else if (wheel.angleDelta.y < 0) {
                            SystemService.audioCommand("down");
                        }
                    }
                }
            }

            // Network Indicator
            Rectangle {
                implicitWidth: netRow.implicitWidth + 14
                implicitHeight: 24
                radius: 5
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                RowLayout {
                    id: netRow
                    anchors.centerIn: parent
                    spacing: 5

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 3
                        color: SystemService.netOnline ? Theme.ok : Theme.danger
                    }

                    Text {
                        text: SystemService.netLabel
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }
                }
            }

            // System Tray (renders only when items exist)
            RowLayout {
                visible: trayRepeater.count > 0
                spacing: 4

                Repeater {
                    id: trayRepeater
                    model: SystemTray.items

                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: 22
                        implicitHeight: 22
                        radius: 4
                        color: trayMouse.containsMouse ? Theme.surfaceAlt : "transparent"

                        Image {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            source: modelData.icon || ""
                            smooth: true
                        }

                        MouseArea {
                            id: trayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                    modelData.display(bar, mapToItem(null, mouse.x, mouse.y).x, bar.height);
                                } else {
                                    modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            // 1-Click Theme Switcher Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 24
                radius: 5
                color: themeBtnMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: themeBtnMouse.containsMouse ? Theme.accent : Theme.border

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: Theme.kanji
                    color: Theme.accent
                    font.family: Theme.fontCjk
                    font.pixelSize: 11
                    font.bold: true
                }

                MouseArea {
                    id: themeBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Theme.cycleNext()
                }
            }

            // Power Menu Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 24
                radius: 5
                color: bar.powerOpen ? Theme.accentDim : (powerBtnMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.width: 1
                border.color: bar.powerOpen ? Theme.accent : Theme.border

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: "⏻"
                    color: bar.powerOpen ? Theme.accentSoft : Theme.inkMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                }

                MouseArea {
                    id: powerBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.powerRequested()
                }
            }
        }
    }
}
