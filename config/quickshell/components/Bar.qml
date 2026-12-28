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
    property bool shortcutsOpen: false
    property bool displayOpen: false

    signal clankerRequested()
    signal calendarRequested()
    signal powerRequested()
    signal shortcutsRequested()
    signal displayRequested()
    signal trayMenuRequested(var menuHandle, string appTitle)

    screen: targetScreen
    visible: targetScreen !== null

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 8
        left: 12
        right: 12
    }

    implicitHeight: 38
    exclusiveZone: 38
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "akit4-oled-bar"

    // Floating OLED glass islands — strictly flat top row (NO notch), primary 4K monitor only
    Item {
        anchors.fill: parent

        // === LEFT ISLAND: Launcher + Workspaces + Active Window (click = Alt+Tab) ===
        Rectangle {
            id: leftIsland
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            implicitWidth: leftSection.implicitWidth + 14
            implicitHeight: 36
            radius: 14
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.90)
            border.width: 1
            border.color: Theme.border

            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }

            RowLayout {
                id: leftSection
                anchors.centerIn: parent
                spacing: 8

                // Clickable Launcher Pill (Akita kanji — opens Rofi Apps on primary monitor)
                Rectangle {
                    implicitWidth: 38
                    implicitHeight: 26
                    radius: 11
                    color: launcherMouse.containsMouse ? Theme.accent : Theme.accentDim
                    border.width: 1
                    border.color: Theme.accent

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "秋田"
                        color: launcherMouse.containsMouse ? Theme.bg : Theme.accentSoft
                        font.family: Theme.fontCjk
                        font.pixelSize: 12
                        font.bold: true

                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        id: launcherMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["rofi", "-m", SystemService.primaryMonitorName || "DP-1", "-show", "drun", "-show-icons"])
                    }
                }

                // Keybinds Cheatsheet Button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 10
                    color: bar.shortcutsOpen ? Theme.accentDim : (helpBtnMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                    border.width: 1
                    border.color: bar.shortcutsOpen ? Theme.accent : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰌌"
                        color: bar.shortcutsOpen ? Theme.accentSoft : Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: helpBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.shortcutsRequested()
                    }
                }

                // 1-Click Theme Switcher Button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 10
                    color: themeBtnMouse.containsMouse ? Theme.accentDim : Theme.surfaceAlt
                    border.width: 1
                    border.color: themeBtnMouse.containsMouse ? Theme.accent : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰏘"
                        color: Theme.accent
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: themeBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.cycleNext()
                    }
                }

                // Subtle separator
                Rectangle {
                    width: 1
                    height: 16
                    color: Theme.border
                }

                Workspaces {}

                // Subtle separator before active window
                Rectangle {
                    visible: SystemService.activeWindowTitle.length > 0
                    width: 1
                    height: 16
                    color: Theme.border
                }

                // Active Window Pill (click title = Alt+Tab, click '—' = minimize active window)
                Rectangle {
                    visible: SystemService.activeWindowTitle.length > 0
                    implicitWidth: Math.min(340, winRow.implicitWidth + 16)
                    implicitHeight: 26
                    radius: 10
                    color: winMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: winMouse.containsMouse ? Theme.accent : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: winRow
                        anchors {
                            fill: parent
                            leftMargin: 8
                            rightMargin: 4
                        }
                        spacing: 6

                        Text {
                            text: "󰖯"
                            color: Theme.accent
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }

                        Text {
                            id: winTitle
                            text: SystemService.activeWindowTitle
                            color: Theme.ink
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            Layout.fillWidth: true

                            Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        }

                        // Subtle Windows-style minimize button ('—') for the active window
                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 18
                            radius: 6
                            z: 2
                            color: minBtnMouse.containsMouse ? Theme.accentDim : "transparent"
                            border.width: 1
                            border.color: minBtnMouse.containsMouse ? Theme.accent : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "─"
                                color: minBtnMouse.containsMouse ? Theme.accentSoft : Theme.inkMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                            }

                            MouseArea {
                                id: minBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached([
                                        "hyprctl", "eval",
                                        "hl.dispatch(hl.dsp.window.move({ workspace = '99', silent = true }))"
                                    ]);
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: winMouse
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            left: parent.left
                            right: parent.right
                            rightMargin: 24
                        }
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["qs", "ipc", "call", "alttab", "next"])
                    }
                }
            }
        }

        // === CENTER ISLAND: Clock + Date (click toggles CalendarPopup) ===
        Rectangle {
            id: clockPill
            anchors.centerIn: parent
            implicitWidth: clockRow.implicitWidth + 26
            implicitHeight: 36
            radius: 14
            color: bar.calendarOpen
                ? Theme.accentDim
                : (clockMouse.containsMouse ? Theme.surfaceHover : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.90))
            border.width: 1
            border.color: bar.calendarOpen ? Theme.accent : (clockMouse.containsMouse ? Theme.borderActive : Theme.border)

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

            // Crisp accent hairline on bottom of center island
            Rectangle {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                }
                width: parent.width * 0.48
                height: 2
                radius: 1
                color: Theme.accent
                opacity: 0.85

                Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }

            RowLayout {
                id: clockRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "󰥔"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                }

                Text {
                    text: clockPill.timeStr
                    color: Theme.ink
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    font.bold: true
                }

                Rectangle {
                    width: 4
                    height: 4
                    radius: 2
                    color: Theme.accentSoft
                }

                Text {
                    text: clockPill.dateStr
                    color: Theme.inkMuted
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                }

                // Pending reminders badge (Mado-style)
                Rectangle {
                    visible: SystemService.pendingReminders > 0
                    implicitWidth: remRow.implicitWidth + 10
                    implicitHeight: 18
                    radius: 9
                    color: Theme.accentDim
                    border.width: 1
                    border.color: Theme.accent

                    Row {
                        id: remRow
                        anchors.centerIn: parent
                        spacing: 3

                        Text {
                            text: "󰄬"
                            color: Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }

                        Text {
                            text: String(SystemService.pendingReminders)
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }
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

        // === RIGHT ISLAND: Brightness + Audio + Clanker IA + Tray + Shortcuts + Theme + Power ===
        Rectangle {
            id: rightIsland
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            implicitWidth: rightSection.implicitWidth + 14
            implicitHeight: 36
            radius: 14
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.90)
            border.width: 1
            border.color: Theme.border

            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }

            RowLayout {
                id: rightSection
                anchors.centerIn: parent
                spacing: 6

                // Live Recording Indicator Pill (visible only while recording a clip; click to stop & save)
                Rectangle {
                    visible: SystemService.isRecording
                    implicitWidth: recRow.implicitWidth + 14
                    implicitHeight: 26
                    radius: 10
                    color: recMouse.containsMouse ? Theme.danger : Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.22)
                    border.width: 1
                    border.color: Theme.danger

                    RowLayout {
                        id: recRow
                        anchors.centerIn: parent
                        spacing: 5

                        Rectangle {
                            width: 7
                            height: 7
                            radius: 4
                            color: recMouse.containsMouse ? Theme.bg : Theme.danger

                            SequentialAnimation on opacity {
                                running: SystemService.isRecording
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.25; duration: 600 }
                                NumberAnimation { from: 0.25; to: 1.0; duration: 600 }
                            }
                        }

                        Text {
                            text: "REC " + SystemService.recElapsed
                            color: recMouse.containsMouse ? Theme.bg : Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: recMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemService.stopRecording()
                    }
                }

                // Display Brightness & Contrast Pill (click opens 3-monitor sliders; scroll adjusts secondary monitors)
                Rectangle {
                    id: brightPill
                    implicitWidth: brightRow.implicitWidth + 14
                    implicitHeight: 26
                    radius: 10
                    color: bar.displayOpen ? Theme.accentDim : (brightMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                    border.width: 1
                    border.color: bar.displayOpen ? Theme.accent : (brightMouse.containsMouse ? Theme.borderActive : "transparent")

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: brightRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: SystemService.secBrightness <= 40 ? "󰃞" : (SystemService.secBrightness <= 75 ? "󰃟" : "󰃠")
                            color: Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                        }

                        Text {
                            text: SystemService.secBrightness + "%"
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: brightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.displayRequested()
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0) {
                                SystemService.brightnessCommand("up");
                            } else if (wheel.angleDelta.y < 0) {
                                SystemService.brightnessCommand("down");
                            }
                        }
                    }
                }

                // Audio Pill (scroll = volume, left click = mute, right click = cycle output sink)
                Rectangle {
                    id: audioPill
                    implicitWidth: audioRow.implicitWidth + 14
                    implicitHeight: 26
                    radius: 10
                    color: audioMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: audioMouse.containsMouse ? Theme.borderActive : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: audioRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: SystemService.audioMuted ? "󰖁" : (SystemService.audioVolume > 50 ? "󰕾" : "󰖀")
                            color: SystemService.audioMuted ? Theme.danger : Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                        }

                        Text {
                            text: SystemService.audioAvailable
                                ? (SystemService.audioMuted ? "MUTE" : (SystemService.audioVolume + "%"))
                                : "--"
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

                // Live AI Quota Pill (5h & Weekly usage % directly on the bar; click toggles IA & GPU)
                Rectangle {
                    id: quotaPill
                    visible: SystemService.quota5hPct >= 0 && SystemService.quotaWeeklyPct >= 0
                    implicitWidth: quotaRow.implicitWidth + 16
                    implicitHeight: 26
                    radius: 10
                    color: bar.clankerOpen ? Theme.accentDim : (quotaMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                    border.width: 1
                    border.color: bar.clankerOpen
                        ? Theme.accent
                        : ((SystemService.quota5hPct >= 90 || SystemService.quotaWeeklyPct >= 90) ? Theme.danger : "transparent")

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: quotaRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰚩"
                            color: Theme.accent
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }

                        Text {
                            text: "5h " + SystemService.quota5hPct + "%"
                            color: SystemService.quota5hPct >= 90
                                ? Theme.danger
                                : (SystemService.quota5hPct >= 70 ? Theme.warn : Theme.ink)
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: SystemService.quota5hPct >= 70
                        }

                        Text {
                            text: "·"
                            color: Theme.inkDim
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }

                        Text {
                            text: "7d " + SystemService.quotaWeeklyPct + "%"
                            color: SystemService.quotaWeeklyPct >= 90
                                ? Theme.danger
                                : (SystemService.quotaWeeklyPct >= 70 ? Theme.warn : Theme.inkMuted)
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: SystemService.quotaWeeklyPct >= 70
                        }
                    }

                    MouseArea {
                        id: quotaMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.clankerRequested()
                    }
                }

                // Clanker IA Pill (Live GPU VRAM/Temp + Tintero state)
                Rectangle {
                    id: clankerPill
                    implicitWidth: clankerRow.implicitWidth + 16
                    implicitHeight: 26
                    radius: 10
                    color: bar.clankerOpen ? Theme.accentDim : (clankerMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                    border.width: 1
                    border.color: bar.clankerOpen ? Theme.accent : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: clankerRow
                        anchors.centerIn: parent
                        spacing: 6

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
                            text: "󰍛"
                            color: Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }

                        Text {
                            text: {
                                if (!SystemService.gpuAvailable) return "IA";
                                const vramGb = (SystemService.gpuVramUsedMb / 1024).toFixed(1);
                                const tag = SystemService.tinteroActive ? " · AI" : "";
                                return vramGb + "G · " + SystemService.gpuTempC + "°C" + tag;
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

                // System Tray (renders only when items exist)
                RowLayout {
                    visible: trayRepeater.count > 0
                    spacing: 4

                    Repeater {
                        id: trayRepeater
                        model: SystemTray.items

                        delegate: Rectangle {
                            id: trayItem
                            required property var modelData
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: 8
                            color: trayMouse.containsMouse ? Theme.surfaceHover : "transparent"

                            Image {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                source: modelData.icon || ""
                                smooth: true
                            }

                            MouseArea {
                                id: trayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const label = modelData.tooltipTitle || modelData.title || modelData.id || "App";
                                    if (mouse.button === Qt.RightButton) {
                                        if (modelData.hasMenu && modelData.menu) {
                                            bar.trayMenuRequested(modelData.menu, label);
                                        }
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        modelData.secondaryActivate();
                                    } else {
                                        if (modelData.onlyMenu && modelData.hasMenu && modelData.menu) {
                                            bar.trayMenuRequested(modelData.menu, label);
                                        } else {
                                            modelData.activate();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 16
                    color: Theme.border
                }

                // Power Menu Button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 10
                    color: bar.powerOpen ? Theme.danger : (powerBtnMouse.containsMouse ? Theme.accentDim : Theme.surfaceAlt)
                    border.width: 1
                    border.color: bar.powerOpen || powerBtnMouse.containsMouse ? Theme.danger : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "⏻"
                        color: bar.powerOpen ? Theme.bg : (powerBtnMouse.containsMouse ? Theme.danger : Theme.inkMuted)
                        font.family: Theme.fontMono
                        font.pixelSize: 13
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
}
