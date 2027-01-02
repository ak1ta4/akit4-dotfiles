import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import ".."

PanelWindow {
    id: bar

    property var targetScreen: null
    property bool hubOpen: false
    property string hubTab: "resumen"
    property bool powerOpen: false
    property bool shortcutsOpen: false
    property bool displayOpen: false

    signal hubRequested(string tab)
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

    implicitHeight: 42
    exclusiveZone: 40
    color: "transparent"

    // Shared OLED bar tokens (even logical sizes align cleanly at 1.5x 4K scaling)
    readonly property int islandHeight: 38
    readonly property int islandRadius: 14
    readonly property int pillHeight: 26
    readonly property int pillRadius: 8
    readonly property color islandBg: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.94)
    readonly property color islandBorder: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.11)
    readonly property color dividerColor: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.12)
    readonly property color pillBg: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.05)
    readonly property color pillBgHover: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.10)
    readonly property color subtleAccentBorder: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)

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
            implicitWidth: leftSection.implicitWidth + 12
            implicitHeight: bar.islandHeight
            radius: bar.islandRadius
            color: bar.islandBg
            border.width: 1
            border.color: bar.islandBorder

            Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }

            RowLayout {
                id: leftSection
                anchors.centerIn: parent
                spacing: 8

                // Clickable Launcher Pill (Akita kanji — opens Rofi Apps on primary monitor)
                Rectangle {
                    implicitWidth: 38
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
                    color: launcherMouse.containsMouse ? Theme.accent : Theme.accentDim
                    border.width: 1
                    border.color: launcherMouse.containsMouse ? Theme.accent : bar.subtleAccentBorder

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

                // Subtle separator
                Rectangle {
                    width: 1
                    height: 16
                    color: bar.dividerColor
                }

                Workspaces {}

                // Subtle separator before active window
                Rectangle {
                    visible: SystemService.activeWindowTitle.length > 0
                    width: 1
                    height: 16
                    color: bar.dividerColor
                }

                // Active Window Pill (click title = Alt+Tab)
                Rectangle {
                    visible: SystemService.activeWindowTitle.length > 0
                    implicitWidth: Math.min(340, winRow.implicitWidth + 16)
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
                    color: winMouse.containsMouse ? bar.pillBgHover : bar.pillBg
                    border.width: 1
                    border.color: winMouse.containsMouse ? bar.subtleAccentBorder : "transparent"

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: winRow
                        anchors {
                            fill: parent
                            leftMargin: 8
                            rightMargin: 8
                        }
                        spacing: 6

                        Item {
                            implicitWidth: 16
                            implicitHeight: 16
                            Layout.alignment: Qt.AlignVCenter

                            readonly property string appIconPath: {
                                const cls = (SystemService.activeWindowClass || "").trim();
                                if (!cls) return "";
                                const low = cls.toLowerCase();
                                try {
                                    const entry = DesktopEntries.heuristicLookup(cls);
                                    if (entry && entry.icon) {
                                        if (entry.icon.startsWith("/")) return "file://" + entry.icon;
                                        const p = Quickshell.iconPath(entry.icon, true);
                                        if (p && p.length > 0) return p;
                                    }
                                    const direct = Quickshell.iconPath(low, true);
                                    if (direct && direct.length > 0) return direct;
                                } catch (e) {}
                                // Fallback: reuse real SystemTray icon if app is in tray (e.g. Orca AppImage)
                                try {
                                    const items = SystemTray.items.values || [];
                                    for (let i = 0; i < items.length; i++) {
                                        const it = items[i];
                                        const hay = ((it.id || "") + " " + (it.title || "") + " " + (it.tooltipTitle || "")).toLowerCase();
                                        if (hay.indexOf(low) !== -1 && it.icon) {
                                            return it.icon;
                                        }
                                    }
                                } catch (e) {}
                                return "";
                            }

                            Image {
                                id: activeAppImg
                                anchors.fill: parent
                                source: parent.appIconPath
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: activeAppImg.status !== Image.Ready
                                text: {
                                    const c = (SystemService.activeWindowClass || "").toLowerCase();
                                    if (c.indexOf("firefox") !== -1) return "󰈹";
                                    if (c.indexOf("kitty") !== -1) return "󰆍";
                                    if (c.indexOf("discord") !== -1) return "󰙯";
                                    if (c.indexOf("spotify") !== -1) return "󰓇";
                                    if (c.indexOf("steam") !== -1) return "󰓓";
                                    if (c.indexOf("code") !== -1 || c.indexOf("cursor") !== -1) return "󰨞";
                                    return "󰖯";
                                }
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }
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
                    }

                    MouseArea {
                        id: winMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["qs", "ipc", "call", "alttab", "next"])
                    }
                }
            }
        }

        // === CENTER ISLAND: Live Media + Clock + Date (click toggles MadoHub) ===
        Rectangle {
            id: clockPill
            anchors.centerIn: parent
            implicitWidth: clockRow.implicitWidth + 24
            implicitHeight: bar.islandHeight
            radius: bar.islandRadius
            color: (bar.hubOpen && bar.hubTab === "resumen")
                ? Theme.accentDim
                : (clockMouse.containsMouse ? Theme.surfaceHover : bar.islandBg)
            border.width: 1
            border.color: bar.hubOpen ? Theme.accent : (clockMouse.containsMouse ? bar.subtleAccentBorder : bar.islandBorder)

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

                // Live Media Ticker with mini album art (Mado-style — visible when music/video is active)
                RowLayout {
                    id: mediaTicker
                    readonly property string titleLine: {
                        for (const line of SystemService.mediaTitle.split(/[\r\n\u0085\u2028\u2029]+/)) {
                            const trimmed = line.trim();
                            if (trimmed.length > 0)
                                return trimmed;
                        }
                        return "";
                    }

                    visible: SystemService.mediaAvailable && titleLine.length > 0
                    spacing: 6

                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 6
                        color: bar.pillBg
                        border.width: 1
                        border.color: bar.islandBorder
                        clip: true
                        Layout.alignment: Qt.AlignVCenter

                        Image {
                            id: miniArt
                            anchors.fill: parent
                            source: SystemService.mediaArt
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: miniArt.status !== Image.Ready
                            text: SystemService.mediaPlaying ? "󰎆" : "󰏤"
                            color: Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    Text {
                        text: mediaTicker.titleLine
                        textFormat: Text.PlainText
                        wrapMode: Text.NoWrap
                        clip: true
                        color: Theme.inkMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        Layout.maximumWidth: 165
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                Text {
                    text: clockPill.timeStr
                    color: Theme.ink
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    font.bold: true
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
                onClicked: bar.hubRequested("resumen")
            }
        }

        // === RIGHT ISLAND: Brightness + Audio + AI Quotas + Tray + Power ===
        Rectangle {
            id: rightIsland
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            implicitWidth: rightSection.implicitWidth + 12
            implicitHeight: bar.islandHeight
            radius: bar.islandRadius
            color: bar.islandBg
            border.width: 1
            border.color: bar.islandBorder

            Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }

            RowLayout {
                id: rightSection
                anchors.centerIn: parent
                spacing: 6

                // Live Recording Indicator Pill (visible only while recording a clip; click to stop & save)
                Rectangle {
                    visible: SystemService.isRecording
                    implicitWidth: recRow.implicitWidth + 14
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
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
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
                    color: bar.displayOpen ? Theme.accentDim : (brightMouse.containsMouse ? bar.pillBgHover : bar.pillBg)
                    border.width: 1
                    border.color: bar.displayOpen ? Theme.accent : (brightMouse.containsMouse ? bar.subtleAccentBorder : "transparent")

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
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
                    color: audioMouse.containsMouse ? bar.pillBgHover : bar.pillBg
                    border.width: 1
                    border.color: audioMouse.containsMouse ? bar.subtleAccentBorder : "transparent"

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
                                bar.hubRequested("audio");
                            } else if (mouse.button === Qt.MiddleButton) {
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

                // AI quotas for Antigravity, OpenCode Go and Codex
                Rectangle {
                    id: aiQuotaPill
                    readonly property int logoSize: 12
                    readonly property int logoVerticalOffset: 0
                    readonly property color labelColor: Qt.rgba(Theme.inkMuted.r, Theme.inkMuted.g, Theme.inkMuted.b, 0.80)
                    readonly property bool hasAgy: SystemService.quota5hPct >= 0 || SystemService.quotaWeeklyPct >= 0
                    readonly property bool hasOc: SystemService.opencode5hPct >= 0 || SystemService.opencode7dPct >= 0 || SystemService.opencode30dPct >= 0
                    readonly property bool hasCodex: SystemService.codex5hPct >= 0 || SystemService.codex7dPct >= 0
                    visible: hasAgy || hasOc || hasCodex
                    implicitWidth: aiQuotaRow.implicitWidth + 18
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
                    color: (bar.hubOpen && bar.hubTab === "ia") ? Theme.accentDim : (aiQuotaMouse.containsMouse ? bar.pillBgHover : bar.pillBg)
                    border.width: 1
                    border.color: (bar.hubOpen && bar.hubTab === "ia")
                        ? Theme.accent
                        : (aiQuotaMouse.containsMouse ? bar.subtleAccentBorder : "transparent")

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Row {
                        id: aiQuotaRow
                        anchors.centerIn: parent
                        spacing: 9

                        // Antigravity group
                        Row {
                            visible: aiQuotaPill.hasAgy
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Image {
                                source: Qt.resolvedUrl("../assets/antigravity-logo.png")
                                width: aiQuotaPill.logoSize
                                height: aiQuotaPill.logoSize
                                sourceSize: Qt.size(36, 36)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: aiQuotaPill.logoVerticalOffset
                            }

                            Text {
                                visible: SystemService.quota5hPct >= 0
                                text: "5h"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.quota5hPct >= 0
                                text: SystemService.quota5hPct + "%"
                                color: SystemService.quota5hPct >= 90 ? Theme.danger : (SystemService.quota5hPct >= 70 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item { width: 3; height: 1; visible: SystemService.quota5hPct >= 0 && SystemService.quotaWeeklyPct >= 0 }

                            Text {
                                visible: SystemService.quotaWeeklyPct >= 0
                                text: "7d"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.quotaWeeklyPct >= 0
                                text: SystemService.quotaWeeklyPct + "%"
                                color: SystemService.quotaWeeklyPct >= 90 ? Theme.danger : (SystemService.quotaWeeklyPct >= 70 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Separator between Antigravity and OpenCode Go
                        Rectangle {
                            visible: aiQuotaPill.hasAgy && aiQuotaPill.hasOc
                            width: 1
                            height: 12
                            color: bar.dividerColor
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        // OpenCode Go group
                        Row {
                            visible: aiQuotaPill.hasOc
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Image {
                                source: Qt.resolvedUrl("../assets/opencode-go-logo.png")
                                width: aiQuotaPill.logoSize
                                height: aiQuotaPill.logoSize
                                sourceSize: Qt.size(36, 36)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: aiQuotaPill.logoVerticalOffset
                            }

                            Text {
                                visible: SystemService.opencode5hPct >= 0
                                text: "5h"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.opencode5hPct >= 0
                                text: SystemService.opencode5hPct + "%"
                                color: SystemService.opencode5hPct >= 90 ? Theme.danger : (SystemService.opencode5hPct >= 70 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item { width: 3; height: 1; visible: SystemService.opencode5hPct >= 0 && SystemService.opencode7dPct >= 0 }

                            Text {
                                visible: SystemService.opencode7dPct >= 0
                                text: "7d"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.opencode7dPct >= 0
                                text: SystemService.opencode7dPct + "%"
                                color: SystemService.opencode7dPct >= 90 ? Theme.danger : (SystemService.opencode7dPct >= 70 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item { width: 3; height: 1; visible: SystemService.opencode30dPct >= 0 }

                            Text {
                                visible: SystemService.opencode30dPct >= 0
                                text: "30d"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.opencode30dPct >= 0
                                text: SystemService.opencode30dPct + "%"
                                color: SystemService.opencode30dPct >= 90 ? Theme.danger : (SystemService.opencode30dPct >= 75 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Separator before Codex
                        Rectangle {
                            visible: (aiQuotaPill.hasAgy || aiQuotaPill.hasOc) && aiQuotaPill.hasCodex
                            width: 1
                            height: 12
                            color: bar.dividerColor
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        // Codex (ChatGPT Plan) group
                        Row {
                            visible: aiQuotaPill.hasCodex
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Image {
                                source: Qt.resolvedUrl("../assets/codex-logo.png")
                                width: aiQuotaPill.logoSize
                                height: aiQuotaPill.logoSize
                                sourceSize: Qt.size(36, 36)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: aiQuotaPill.logoVerticalOffset
                            }

                            Text {
                                visible: SystemService.codex5hPct >= 0
                                text: "5h"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.codex5hPct >= 0
                                text: SystemService.codex5hPct + "%"
                                color: SystemService.codex5hPct >= 90 ? Theme.danger : (SystemService.codex5hPct >= 70 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item { width: 3; height: 1; visible: SystemService.codex5hPct >= 0 && SystemService.codex7dPct >= 0 }

                            Text {
                                visible: SystemService.codex7dPct >= 0
                                text: "7d"
                                color: aiQuotaPill.labelColor
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: SystemService.codex7dPct >= 0
                                text: SystemService.codex7dPct + "%"
                                color: SystemService.codex7dPct >= 90 ? Theme.danger : (SystemService.codex7dPct >= 70 ? Theme.warn : Theme.ink)
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    MouseArea {
                        id: aiQuotaMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.hubRequested("ia")
                    }
                }

                // Peripheral Batteries (mouse / keyboard — visible when reported by upower/sysfs)
                Repeater {
                    model: SystemService.batteries
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: batRow.implicitWidth + 12
                        implicitHeight: bar.pillHeight
                        radius: bar.pillRadius
                        color: bar.pillBg
                        border.width: 1
                        border.color: "transparent"
                        RowLayout {
                            id: batRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                text: modelData.kind === "mouse" ? "󰍽" : (modelData.kind === "keyboard" ? "󰌌" : "󰁹")
                                color: modelData.pct <= 20 ? Theme.danger : Theme.accentSoft
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }
                            Text {
                                text: modelData.pct + "%"
                                color: modelData.pct <= 20 ? Theme.danger : Theme.ink
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                // Direct System Tray (clean, no drawer)
                RowLayout {
                    visible: trayRepeater.count > 0
                    spacing: 4

                    Repeater {
                        id: trayRepeater
                        model: SystemTray.items

                        delegate: Rectangle {
                            id: trayItem
                            required property var modelData
                            implicitWidth: bar.pillHeight
                            implicitHeight: bar.pillHeight
                            radius: bar.pillRadius
                            color: trayMouse.containsMouse ? bar.pillBgHover : "transparent"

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
                    color: bar.dividerColor
                }

                // Power Menu Button
                Rectangle {
                    implicitWidth: bar.pillHeight
                    implicitHeight: bar.pillHeight
                    radius: bar.pillRadius
                    color: bar.powerOpen ? Theme.danger : (powerBtnMouse.containsMouse ? Theme.accentDim : bar.pillBg)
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
