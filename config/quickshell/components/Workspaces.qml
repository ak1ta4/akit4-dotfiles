import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import ".."

RowLayout {
    id: wsRoot
    spacing: 5

    readonly property var kanjiLabels: ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
    readonly property int activeId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    function isOccupied(wsId) {
        const list = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === wsId) return true;
        }
        return false;
    }

    // Primary 4K monitor workspaces 1-4 only (GNOME primary-display style; side monitors L/R stay fixed)
    Repeater {
        model: [1, 2, 3, 4]

        delegate: Rectangle {
            id: pill
            required property int modelData

            readonly property bool isActive: wsRoot.activeId === modelData
            readonly property bool occupied: wsRoot.isOccupied(modelData)
            readonly property bool shouldShow: modelData <= 4 || isActive || occupied

            visible: shouldShow
            implicitWidth: isActive ? 34 : 26
            implicitHeight: 26
            radius: 8
            color: isActive
                ? Theme.accent
                : (wsMouse.containsMouse ? Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.10) : (occupied ? Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.05) : "transparent"))
            border.width: 1
            border.color: isActive
                ? "transparent"
                : (wsMouse.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) : (occupied ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.26) : "transparent"))

            Behavior on implicitWidth {
                NumberAnimation { duration: 180; easing.type: Easing.OutExpo }
            }
            Behavior on color {
                ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            Behavior on border.color {
                ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            Text {
                anchors.centerIn: parent
                text: wsRoot.kanjiLabels[modelData - 1] || String(modelData)
                color: pill.isActive ? Theme.bg : (pill.occupied ? Theme.ink : Theme.inkDim)
                font.family: Theme.fontCjk
                font.pixelSize: 12
                font.bold: pill.isActive || pill.occupied

                Behavior on color {
                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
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
