import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: powerWin

    property var targetScreen: null
    property bool shown: false

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || powerSlide.running)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-power-menu"

    readonly property var actions: [
        { label: "Bloquear",   key: "Lock",    cmd: ["hyprlock"],                  danger: false },
        { label: "Suspender",  key: "Sleep",   cmd: ["systemctl", "suspend"],      danger: false },
        { label: "Cerrar ses.",key: "Exit",    cmd: ["sh", "-c", "hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1 || hyprctl dispatch exit"], danger: false },
        { label: "Reiniciar",  key: "Reboot",  cmd: ["systemctl", "reboot"],       danger: true  },
        { label: "Apagar",     key: "Off",     cmd: ["systemctl", "poweroff"],     danger: true  }
    ]

    MouseArea {
        anchors.fill: parent
        enabled: powerWin.shown
        onClicked: powerWin.closeRequested()
    }

    Rectangle {
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 12
            rightMargin: 12
        }
        width: 196
        height: powerCol.implicitHeight + 20
        radius: 14
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        opacity: powerWin.shown ? 1.0 : 0.0
        transform: Translate {
            y: powerWin.shown ? 0 : -12
            Behavior on y {
                NumberAnimation { id: powerSlide; duration: 200; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            id: powerCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 10
            }
            spacing: 4

            Repeater {
                model: powerWin.actions

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 5
                    color: itemMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: itemMouse.containsMouse
                        ? (modelData.danger ? Theme.danger : Theme.accent)
                        : Theme.border

                    Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10

                        Text {
                            text: modelData.label
                            color: modelData.danger && itemMouse.containsMouse ? Theme.danger : Theme.ink
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }

                        Text {
                            text: modelData.key
                            color: Theme.inkDim
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            powerWin.closeRequested();
                            SystemService.runPowerAction(modelData.cmd);
                        }
                    }
                }
            }
        }
    }
}
