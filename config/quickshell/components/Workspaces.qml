import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import ".."

RowLayout {
    id: wsRoot
    spacing: 4

    readonly property var kanjiLabels: ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
    readonly property int activeId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    function isOccupied(wsId) {
        const list = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === wsId) return true;
        }
        return false;
    }

    // Workspaces 1-4 always visible (pinned on primary), plus 5-9 when active or occupied
    Repeater {
        model: [1, 2, 3, 4, 5, 6, 7, 8, 9]

        delegate: Rectangle {
            id: pill
            required property int modelData

            readonly property bool isActive: wsRoot.activeId === modelData
            readonly property bool occupied: wsRoot.isOccupied(modelData)
            readonly property bool shouldShow: modelData <= 4 || isActive || occupied

            visible: shouldShow
            implicitWidth: isActive ? 34 : 24
            implicitHeight: 22
            radius: 5
            color: isActive ? Theme.accentDim : (wsMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
            border.width: 1
            border.color: isActive ? Theme.accent : (occupied ? Theme.border : "transparent")

            Behavior on implicitWidth {
                NumberAnimation { duration: 180; easing.type: Easing.OutExpo }
            }
            Behavior on color {
                ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            Behavior on border.color {
                ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            Row {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: wsRoot.kanjiLabels[modelData - 1] || String(modelData)
                    color: pill.isActive ? Theme.ink : (pill.occupied ? Theme.inkMuted : Theme.inkDim)
                    font.family: Theme.fontCjk
                    font.pixelSize: 11
                    font.bold: pill.isActive

                    Behavior on color {
                        ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }
                }

                // Subtle status dot for occupied or active workspace
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.isActive || pill.occupied
                    width: pill.isActive ? 5 : 3
                    height: pill.isActive ? 5 : 3
                    radius: 3
                    color: pill.isActive ? Theme.accent : Theme.accentSoft
                    opacity: pill.isActive ? 1.0 : 0.65

                    Behavior on width {
                        NumberAnimation { duration: 160; easing.type: Easing.OutExpo }
                    }
                    Behavior on color {
                        ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }
                }
            }

            MouseArea {
                id: wsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["sh", "-c", "hyprctl dispatch \"hl.dsp.focus({ workspace = '" + modelData + "' })\" >/dev/null 2>&1 || hyprctl dispatch workspace " + modelData])
            }
        }
    }
}
