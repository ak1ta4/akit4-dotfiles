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
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-shortcuts-popup"

    readonly property var sections: [
        {
            title: "ESENCIALES (DEBIAN GNOME)",
            items: [
                { k: "Ctrl + Q / Alt + F2",      d: "Lanzador de apps (Rofi)" },
                { k: "Alt + Tab / Super + Tab",  d: "Selector visual de ventanas" },
                { k: "Ctrl + Alt + T / Super + ↵", d: "Abrir terminal (Kitty)" },
                { k: "Super + E",                d: "Gestor de archivos" },
                { k: "Alt + F4 / Super + Q",     d: "Cerrar ventana activa" },
                { k: "Ctrl + C / Ctrl + V",      d: "Copiar / Pegar (también en Kitty)" },
                { k: "Super + V",                d: "Historial portapapeles (Win+V)" }
            ]
        },
        {
            title: "VENTANAS, MONITORES Y ESCRITORIOS",
            items: [
                { k: "Super + Flechas",          d: "Redimensionar ventana (mantener)" },
                { k: "Alt + F10 / Super + F",    d: "Maximizar / Pantalla completa" },
                { k: "Super + M / Shift + M",    d: "Minimizar / Ver minimizadas" },
                { k: "Super + 1 / 2 / 3",        d: "Ir a pantalla Izq / Centro / Der" },
                { k: "Super + Shift + 1 / 2 / 3", d: "Mover ventana a pantalla 1 / 2 / 3" },
                { k: "Super + Shift + ← / →",    d: "Mover ventana a monitor izq / der" },
                { k: "Super + Alt + ← / →",      d: "Cambiar escritorio (+Shift mueve)" }
            ]
        },
        {
            title: "SISTEMA Y OLED",
            items: [
                { k: "Super + Shift + I / Alt + Q", d: "Panel Clanker IA (GPU/Tintero)" },
                { k: "Super + Shift + T",        d: "Cambiar tema OLED (sakura/cyan/amber)" },
                { k: "Super + Shift + W",        d: "Siguiente fondo de pantalla" },
                { k: "Super + Shift + A",        d: "Cambiar salida de audio" },
                { k: "Print / Super + Shift + S", d: "Captura de área (copia + edita)" },
                { k: "Super + L / Super + F1",   d: "Bloquear pantalla / Esta ayuda" }
            ]
        }
    ]

    MouseArea {
        anchors.fill: parent
        enabled: helpWin.shown
        onClicked: helpWin.closeRequested()
    }

    Rectangle {
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 6
            rightMargin: 12
        }
        width: 440
        height: contentCol.implicitHeight + 28
        radius: 14
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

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
