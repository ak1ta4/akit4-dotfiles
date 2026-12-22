import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: helpWin

    property var targetScreen: null
    property bool shown: false

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || helpSlide.running)

    anchors {
        top: true
        right: true
    }

    margins {
        top: 54
        right: 12
    }

    implicitWidth: 440
    implicitHeight: contentCol.implicitHeight + 28
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-shortcuts-popup"

    readonly property var sections: [
        {
            title: "ESENCIALES",
            items: [
                { k: "Ctrl + Q / Super + Space", d: "Lanzador de apps (Rofi)" },
                { k: "Alt + Tab",                d: "Selector visual de ventanas" },
                { k: "Alt + Enter",              d: "Abrir terminal (Kitty)" },
                { k: "Super + E",                d: "Gestor de archivos" },
                { k: "Alt + Shift + Q / Super + W", d: "Cerrar ventana activa" },
                { k: "Super + F1 / Alt + F1",    d: "Mostrar / ocultar atajos" }
            ]
        },
        {
            title: "VENTANAS Y MONITORES",
            items: [
                { k: "Alt + F",                  d: "Pantalla completa" },
                { k: "Alt + Shift + Space",      d: "Flotante centrada" },
                { k: "Alt + Flechas / HJKL",     d: "Mover foco" },
                { k: "Alt + Shift + Flechas",    d: "Mover ventana" },
                { k: "Super + Shift + ← / →",    d: "Enviar ventana a otro monitor" },
                { k: "Alt + 1..4 / 5..9",        d: "Escritorios del monitor / globales" }
            ]
        },
        {
            title: "SISTEMA Y OLED",
            items: [
                { k: "Alt + Q / Super + Shift + I", d: "Panel Clanker IA (GPU/Tintero)" },
                { k: "Ctrl + Alt + T",           d: "Cambiar tema OLED (sakura/cyan/amber)" },
                { k: "Ctrl + Alt + W",           d: "Siguiente fondo de pantalla" },
                { k: "Ctrl + Alt + Z",           d: "Cambiar salida de audio" },
                { k: "Super + Shift + S",        d: "Captura de área (copia + edita)" },
                { k: "Super + L",                d: "Bloquear pantalla" }
            ]
        }
    ]

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive

        opacity: helpWin.shown ? 1.0 : 0.0
        transform: Translate {
            y: helpWin.shown ? 0 : -12
            Behavior on y {
                NumberAnimation { id: helpSlide; duration: 200; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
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

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "󰌌"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                }

                Text {
                    text: "ATAJOS DE TECLADO"
                    color: Theme.ink
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 12
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: helpWin.closeRequested()
                    }
                }
            }

            Repeater {
                model: helpWin.sections

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: secCol.implicitHeight + 16
                    radius: 10
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: secCol
                        anchors {
                            fill: parent
                            margins: 8
                        }
                        spacing: 5

                        Text {
                            text: modelData.title
                            color: Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }

                        Repeater {
                            model: modelData.items

                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    implicitWidth: keyTxt.implicitWidth + 12
                                    implicitHeight: 20
                                    radius: 6
                                    color: Theme.surfaceAlt
                                    border.width: 1
                                    border.color: Theme.border

                                    Text {
                                        id: keyTxt
                                        anchors.centerIn: parent
                                        text: modelData.k
                                        color: Theme.ink
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Text {
                                    text: modelData.d
                                    color: Theme.inkMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
