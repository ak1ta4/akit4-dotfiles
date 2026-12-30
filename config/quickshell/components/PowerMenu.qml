import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

PanelWindow {
    id: powerWin

    property var targetScreen: null
    property bool shown: false

    signal closeRequested()
    signal settingsRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || powerSlide.running)

    anchors {
        top: true
        right: true
    }

    margins {
        top: 10
        right: 12
    }

    implicitWidth: 276
    implicitHeight: Math.max(240, powerCol.implicitHeight + 24)

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "akit4-power-menu"

    readonly property var actions: [
        { icon: "󰌾", label: "Bloquear",  sub: "Bloquear sesión actual", key: "SUPER+L", cmd: ["hyprlock"],             danger: false },
        { icon: "󰤄", label: "Suspender", sub: "Modo bajo consumo",      key: "",        cmd: ["systemctl", "suspend"], danger: false },
        { icon: "󰜉", label: "Reiniciar", sub: "Reiniciar Arch Linux",   key: "",        cmd: ["systemctl", "reboot"],  danger: true  },
        { icon: "⏻", label: "Apagar",    sub: "Apagar el equipo",       key: "",        cmd: ["systemctl", "poweroff"],danger: true  }
    ]

    HyprlandFocusGrab {
        windows: [ powerWin ]
        active: powerWin.shown
        onCleared: powerWin.closeRequested()
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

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
                margins: 12
            }
            spacing: 8

            // Mado User Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    implicitWidth: 36; implicitHeight: 36; radius: 18
                    color: Theme.accentDim
                    border.width: 1; border.color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: "A"
                        color: Theme.accentSoft
                        font.family: Theme.fontSans
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { text: "akit4"; color: Theme.ink; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                    Text { text: "Arch Linux · activo " + SystemService.uptimeStr; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                }

                Rectangle {
                    implicitWidth: 40; implicitHeight: 20; radius: 6
                    color: Theme.surfaceAlt
                    border.width: 1; border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "OLED"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

            // Action Cards
            Repeater {
                model: powerWin.actions

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 44
                    radius: 10
                    color: itemMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: itemMouse.containsMouse
                        ? (modelData.danger ? Theme.danger : Theme.accent)
                        : Theme.border

                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                        spacing: 10

                        Text {
                            text: modelData.icon
                            color: modelData.danger && itemMouse.containsMouse ? Theme.danger : Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: modelData.label
                                color: modelData.danger && itemMouse.containsMouse ? Theme.danger : Theme.ink
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                text: modelData.sub
                                color: Theme.inkDim
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            visible: modelData.key.length > 0
                            implicitWidth: keyTxt.implicitWidth + 10
                            implicitHeight: 20
                            radius: 5
                            color: Theme.surfaceAlt
                            border.width: 1; border.color: Theme.border
                            Text { id: keyTxt; anchors.centerIn: parent; text: modelData.key; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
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

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

            // Bottom quick row
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 30; radius: 8
                    color: exitM.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1; border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "Cerrar sesión"; color: Theme.inkMuted; font.pixelSize: 11 }
                    MouseArea {
                        id: exitM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            powerWin.closeRequested();
                            SystemService.runPowerAction(["sh", "-c", "hyprctl eval 'hl.dispatch(hl.dsp.exit())' >/dev/null 2>&1 || hyprctl dispatch exit"]);
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 68; implicitHeight: 30; radius: 8
                    color: setM.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1; border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "Ajustes"; color: Theme.inkMuted; font.pixelSize: 11 }
                    MouseArea {
                        id: setM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: powerWin.settingsRequested()
                    }
                }
            }
        }
    }
}
