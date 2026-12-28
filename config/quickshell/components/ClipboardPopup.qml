import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

PanelWindow {
    id: clipWin

    property var targetScreen: null
    property bool shown: false
    property var allItems: []
    property string query: ""
    property int selectedIndex: 0

    readonly property var filteredItems: {
        const q = query.trim().toLowerCase();
        if (!q) return allItems;
        return allItems.filter(it => (it.label || "").toLowerCase().indexOf(q) !== -1);
    }

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || clipSlide.running)

    // Slightly above vertical center on primary monitor
    anchors {
        top: true
    }

    margins {
        top: 340
    }

    implicitWidth: 580
    implicitHeight: 520

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "akit4-clipboard-popup"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [ clipWin ]
        active: clipWin.shown
        onCleared: clipWin.closeRequested()
    }

    property Process _listProc: Process {
        command: [SystemService.homeDir + "/.local/bin/clipboard-backend.sh", "list"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                if (!data || data.trim().length === 0) return;
                try {
                    const parsed = JSON.parse(data);
                    if (Array.isArray(parsed)) {
                        clipWin.allItems = parsed;
                        if (clipWin.selectedIndex >= parsed.length) clipWin.selectedIndex = 0;
                    }
                } catch (e) {}
            }
        }
    }

    function refresh() {
        if (!_listProc.running) {
            _listProc.running = true;
        }
    }

    function pasteItem(item) {
        if (!item || !item.id) return;
        clipWin.closeRequested();
        Quickshell.execDetached([
            SystemService.homeDir + "/.local/bin/clipboard-backend.sh",
            "paste",
            String(item.id),
            item.isImage ? "1" : "0",
            String(item.mime || "image/png")
        ]);
    }

    onShownChanged: {
        if (shown) {
            query = "";
            selectedIndex = 0;
            listView.contentY = 0;
            refresh();
            searchInput.forceActiveFocus();
        }
    }

    Component.onCompleted: refresh()

    // Background refresh every 8s so opening Super+V has 0ms perceived latency
    Timer {
        interval: 8000
        running: true
        repeat: true
        onTriggered: if (!clipWin.shown) clipWin.refresh()
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        opacity: clipWin.shown ? 1.0 : 0.0
        scale: clipWin.shown ? 1.0 : 0.97
        transform: Translate {
            y: clipWin.shown ? 0 : -10
            Behavior on y {
                NumberAnimation { id: clipSlide; duration: 130; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutExpo } }

        ColumnLayout {
            anchors {
                fill: parent
                margins: 12
            }
            spacing: 10

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 10
                color: Theme.surfaceAlt
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.accent : Theme.border

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 10
                    }
                    spacing: 8

                    Text {
                        text: "󰅌"
                        color: Theme.accent
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.ink
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        clip: true
                        text: clipWin.query
                        onTextChanged: {
                            clipWin.query = text;
                            clipWin.selectedIndex = 0;
                            listView.positionViewAtBeginning();
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Buscar en el portapapeles... (Enter o clic para pegar)"
                            color: Theme.inkDim
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Keys.onPressed: event => {
                            const n = clipWin.filteredItems.length;
                            if (event.key === Qt.Key_Escape) {
                                clipWin.closeRequested();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                if (n > 0) {
                                    clipWin.selectedIndex = Math.min(n - 1, clipWin.selectedIndex + 1);
                                    listView.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                if (n > 0) {
                                    clipWin.selectedIndex = Math.max(0, clipWin.selectedIndex - 1);
                                    listView.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (n > 0 && clipWin.selectedIndex < n) {
                                    clipWin.pasteItem(clipWin.filteredItems[clipWin.selectedIndex]);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        text: clipWin.filteredItems.length + ""
                        color: Theme.inkDim
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }
            }

            // 240 Hz GPU-accelerated scrollable list with visible draggable scrollbar
            ListView {
                id: listView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 3500
                maximumFlickVelocity: 4000
                model: clipWin.filteredItems

                ScrollBar.vertical: ScrollBar {
                    id: vbar
                    policy: ScrollBar.AlwaysOn
                    width: 7
                    background: Rectangle {
                        radius: 4
                        color: Theme.surfaceAlt
                    }
                    contentItem: Rectangle {
                        implicitWidth: 7
                        radius: 4
                        color: vbar.pressed ? Theme.accentSoft : Theme.accent
                        opacity: vbar.active || vbar.hovered ? 0.95 : 0.65
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                }

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool isSel: index === clipWin.selectedIndex || rowMouse.containsMouse

                    width: listView.width - 12
                    height: modelData.isImage ? 62 : 40
                    radius: 10
                    color: isSel ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: isSel ? Theme.accent : Theme.border

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 10
                            rightMargin: 10
                        }
                        spacing: 10

                        // Real image thumbnail (96px cached JPG, async GPU upload)
                        Rectangle {
                            visible: modelData.isImage
                            implicitWidth: 68
                            implicitHeight: 46
                            radius: 7
                            clip: true
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: Theme.border

                            Image {
                                anchors.fill: parent
                                anchors.margins: 1
                                source: modelData.thumb || ""
                                asynchronous: true
                                cache: true
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                            }
                        }

                        Text {
                            visible: !modelData.isImage
                            text: "󰦨"
                            color: isSel ? Theme.accentSoft : Theme.inkDim
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.label || ""
                            textFormat: Text.PlainText
                            color: isSel ? Theme.ink : Theme.inkMuted
                            font.family: modelData.isImage ? Theme.fontMono : Theme.fontSans
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: clipWin.selectedIndex = index
                        onClicked: clipWin.pasteItem(modelData)
                    }
                }
            }
        }
    }
}
