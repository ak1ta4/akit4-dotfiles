import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

PanelWindow {
    id: overlay

    property var targetScreen: null
    property bool shown: false
    property var windows: []
    property int selectedIndex: 0
    property double _lastAcceptMs: 0

    screen: targetScreen
    visible: targetScreen !== null && (shown || fadeAnim.running)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "akit4-alttab"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function appIconSource(cls) {
        const c = (cls || "").trim();
        if (!c) return "";
        try {
            const entry = DesktopEntries.heuristicLookup(c);
            if (entry && entry.icon && entry.icon.length > 0) {
                if (entry.icon.startsWith("/")) return "file://" + entry.icon;
                const p = Quickshell.iconPath(entry.icon, true);
                if (p && p.length > 0) return p;
            }
        } catch (e) {}
        try {
            const direct = Quickshell.iconPath(c.toLowerCase(), true);
            if (direct && direct.length > 0) return direct;
        } catch (e) {}
        return "";
    }

    function appGlyph(cls) {
        const c = (cls || "").toLowerCase();
        if (c.indexOf("firefox") !== -1) return "󰈹";
        if (c.indexOf("chrom") !== -1 || c.indexOf("brave") !== -1) return "󰊯";
        if (c.indexOf("kitty") !== -1 || c.indexOf("alacritty") !== -1 || c.indexOf("foot") !== -1) return "󰆍";
        if (c.indexOf("discord") !== -1 || c.indexOf("vesktop") !== -1) return "󰙯";
        if (c.indexOf("spotify") !== -1) return "󰓇";
        if (c.indexOf("code") !== -1 || c.indexOf("cursor") !== -1) return "󰨞";
        if (c.indexOf("thunar") !== -1 || c.indexOf("dolphin") !== -1 || c.indexOf("nautilus") !== -1) return "󰉋";
        if (c.indexOf("obsidian") !== -1) return "󱓧";
        if (c.indexOf("steam") !== -1) return "󰓓";
        if (c.indexOf("mpv") !== -1 || c.indexOf("vlc") !== -1) return "󰕼";
        return "󰖯";
    }

    property Process _clientsProc: Process {
        command: ["hyprctl", "clients", "-j"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const raw = JSON.parse(data);
                    const list = raw
                        .filter(w => w && w.mapped && !w.hidden && w.address)
                        .sort((a, b) => (a.focusHistoryID ?? 999) - (b.focusHistoryID ?? 999))
                        .map((w, idx) => {
                            const wsName = w.workspace ? String(w.workspace.name || w.workspace.id) : "";
                            const isMin = wsName === "99" || wsName.startsWith("special:");
                            return {
                                address: String(w.address),
                                cls: String(w.class || w.initialClass || "App"),
                                title: String(w.title || w.class || "Ventana"),
                                ws: isMin ? "MIN" : wsName,
                                isMinimized: isMin,
                                isCurrent: idx === 0 && !isMin
                            };
                        });
                    overlay.windows = list;
                    if (overlay.selectedIndex >= list.length) {
                        overlay.selectedIndex = list.length > 0 ? 0 : 0;
                    }
                } catch (e) {}
            }
        }
    }

    function refreshClients() {
        if (!_clientsProc.running) {
            _clientsProc.running = true;
        }
    }

    function step(delta) {
        if (windows.length === 0) {
            refreshClients();
            return;
        }
        const now = Date.now();
        if (!shown) {
            // First tap: highlight previous window (index 1) if >1 windows, else current (0)
            selectedIndex = windows.length > 1
                ? (delta >= 0 ? 1 : windows.length - 1)
                : 0;
            // Fast Alt+Tab race guard: if Alt release arrived just before IPC 'next', switch immediately!
            if (_lastAcceptMs > 0 && (now - _lastAcceptMs) < 180) {
                _lastAcceptMs = 0;
                focusAt(selectedIndex);
                return;
            }
            shown = true;
        } else {
            selectedIndex = (selectedIndex + delta + windows.length) % windows.length;
        }
    }

    function focusAt(idx) {
        if (idx >= 0 && idx < windows.length) {
            const win = windows[idx];
            const addr = win.address;
            if (addr && addr.length > 0) {
                if (win.isMinimized) {
                    Quickshell.execDetached([
                        "sh", "-c",
                        "ws=$(hyprctl monitors -j | jq -r '.[] | select(.focused == true) | .activeWorkspace.name' | head -n1); " +
                        "ws=${ws:-1}; " +
                        "case \"$ws\" in L|R) ws=\"name:$ws\" ;; esac; " +
                        "hyprctl eval \"hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' })); hl.dispatch(hl.dsp.window.move({ workspace = '$ws' })); hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' }))\""
                    ]);
                } else {
                    Quickshell.execDetached([
                        "hyprctl", "eval",
                        "hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' }))"
                    ]);
                }
            }
        }
        shown = false;
        refreshClients();
    }

    function accept() {
        if (!shown) {
            _lastAcceptMs = Date.now();
            return;
        }
        _lastAcceptMs = 0;
        focusAt(selectedIndex);
    }

    function cancel() {
        shown = false;
    }

    // Keep cached client list always fresh on Hyprland window events (0ms open latency)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name || "";
            if (!overlay.shown && (n === "activewindow" || n === "activewindowv2" || n === "openwindow" || n === "closewindow" || n === "movewindow")) {
                overlay.refreshClients();
            }
        }
    }

    Component.onCompleted: {
        refreshClients();
    }

    // Keyboard handler: forceActiveFocus() guarantees Qt receives Alt/Super key release (true Windows Alt+Tab)
    onShownChanged: {
        if (shown) {
            keyCatcher.forceActiveFocus();
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: overlay.shown

        Keys.onPressed: event => {
            if (!overlay.shown) return;
            if (event.key === Qt.Key_Escape) {
                overlay.cancel();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                overlay.accept();
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                overlay.step(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                overlay.step(-1);
                event.accepted = true;
            }
        }

        Keys.onReleased: event => {
            if (!overlay.shown) return;
            if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr || event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R) {
                overlay.accept();
                event.accepted = true;
            }
        }
    }

    // Click outside backdrop to cancel
    MouseArea {
        anchors.fill: parent
        enabled: overlay.shown
        onClicked: overlay.cancel()
    }

    // Centered Windows-style horizontal card strip
    Rectangle {
        id: container
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, grid.implicitWidth + 32)
        height: grid.implicitHeight + 32
        radius: 18
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.94)
        border.width: 1
        border.color: Theme.borderActive

        opacity: overlay.shown ? 1.0 : 0.0
        scale: overlay.shown ? 1.0 : 0.96

        Behavior on opacity {
            NumberAnimation { id: fadeAnim; duration: 120; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 140; easing.type: Easing.OutExpo }
        }

        GridLayout {
            id: grid
            anchors.centerIn: parent
            columns: Math.min(6, Math.max(1, overlay.windows.length))
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: overlay.windows

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: index === overlay.selectedIndex

                    implicitWidth: 196
                    implicitHeight: 132
                    radius: 14
                    color: isSelected ? Theme.surfaceHover : (cardMouse.containsMouse ? Theme.surfaceAlt : Theme.surface)
                    border.width: isSelected ? 2 : 1
                    border.color: isSelected ? Theme.accent : Theme.border

                    Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }

                    ColumnLayout {
                        anchors {
                            fill: parent
                            margins: 12
                        }
                        spacing: 8

                        // Top row: WS pill + "ACTUAL" badge on index 0
                        RowLayout {
                            Layout.fillWidth: true

                            Rectangle {
                                implicitWidth: wsLbl.implicitWidth + 10
                                implicitHeight: 18
                                radius: 6
                                color: Theme.surfaceAlt
                                border.width: 1
                                border.color: Theme.border

                                Text {
                                    id: wsLbl
                                    anchors.centerIn: parent
                                    text: modelData.isMinimized ? "MIN" : ("WS " + modelData.ws)
                                    color: modelData.isMinimized ? Theme.accentSoft : Theme.inkMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: modelData.isMinimized
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                visible: modelData.isCurrent
                                implicitWidth: curLbl.implicitWidth + 10
                                implicitHeight: 18
                                radius: 6
                                color: Theme.accentDim
                                border.width: 1
                                border.color: Theme.accent

                                Text {
                                    id: curLbl
                                    anchors.centerIn: parent
                                    text: "ACTUAL"
                                    color: Theme.accentSoft
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        // App icon badge (real desktop icon with Nerd Font fallback)
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: 50
                            implicitHeight: 50
                            radius: 14
                            color: isSelected ? Theme.accentDim : Theme.surfaceAlt
                            border.width: 1
                            border.color: isSelected ? Theme.accent : Theme.border

                            Image {
                                id: appIconImg
                                anchors.centerIn: parent
                                width: 32
                                height: 32
                                source: overlay.appIconSource(modelData.cls)
                                sourceSize.width: 64
                                sourceSize.height: 64
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: appIconImg.status !== Image.Ready
                                text: overlay.appGlyph(modelData.cls)
                                color: isSelected ? Theme.accentSoft : Theme.ink
                                font.family: Theme.fontMono
                                font.pixelSize: 24
                            }
                        }

                        // Window title
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.title
                            color: isSelected ? Theme.ink : Theme.inkMuted
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.bold: isSelected
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.focusAt(index)
                    }
                }
            }
        }
    }
}
