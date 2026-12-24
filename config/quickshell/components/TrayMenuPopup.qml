import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

PanelWindow {
    id: trayWin

    property var targetScreen: null
    property bool shown: false
    property var menuHandle: null
    property string appTitle: ""

    readonly property string cleanTitle: {
        let s = String(appTitle || "").trim();
        if (!s) return "";
        // Strip ugly Electron/AppIndicator/DBus suffixes like "orca_status_icon_1", "spotify-tray-2"
        s = s.replace(/[_-]status[_-]icon([_-]\d+)?$/i, "")
             .replace(/[_-]tray([_-]icon)?([_-]\d+)?$/i, "")
             .replace(/[_-]indicator([_-]\d+)?$/i, "")
             .replace(/[_-]client$/i, "")
             .replace(/[_-]+\d+$/i, "")
             .replace(/[_-]+/g, " ")
             .trim();
        if (!s || /^chrome$/i.test(s)) return "APP";
        return s.toUpperCase();
    }

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || traySlide.running)

    anchors {
        top: true
        right: true
    }

    margins {
        top: 12
        right: 12
    }

    implicitWidth: 236
    implicitHeight: Math.max(80, Math.min(480, menuCol.implicitHeight + 22))

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-tray-menu"

    HyprlandFocusGrab {
        windows: [ trayWin ]
        active: trayWin.shown
        onCleared: trayWin.closeRequested()
    }

    QsMenuOpener {
        id: opener
        menu: trayWin.shown ? trayWin.menuHandle : null
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        clip: true
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        opacity: trayWin.shown ? 1.0 : 0.0
        transform: Translate {
            y: trayWin.shown ? 0 : -10
            Behavior on y {
                NumberAnimation { id: traySlide; duration: 160; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
        }

        Flickable {
            anchors {
                fill: parent
                margins: 10
            }
            contentHeight: menuCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: menuCol
                width: parent.width
                spacing: 3

                // Clean header with formatted app name
                RowLayout {
                    visible: trayWin.cleanTitle.length > 0
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4

                    Text {
                        text: trayWin.cleanTitle
                        color: Theme.accentSoft
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    visible: trayWin.cleanTitle.length > 0
                    Layout.fillWidth: true
                    Layout.bottomMargin: 3
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: opener.children

                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: modelData.isSeparator ? 9 : 28

                        Rectangle {
                            visible: modelData.isSeparator
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 1
                            color: Theme.border
                        }

                        Rectangle {
                            visible: !modelData.isSeparator
                            anchors.fill: parent
                            radius: 8
                            color: itemMouse.containsMouse && modelData.enabled ? Theme.surfaceHover : "transparent"
                            border.width: 1
                            border.color: itemMouse.containsMouse && modelData.enabled ? Theme.accent : "transparent"

                            Behavior on color { ColorAnimation { duration: 110; easing.type: Easing.OutCubic } }

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                spacing: 8

                                Text {
                                    text: (modelData.text || "").replace(/&/g, "")
                                    color: !modelData.enabled
                                        ? Theme.inkDim
                                        : (itemMouse.containsMouse ? Theme.ink : Theme.inkMuted)
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: modelData.hasChildren
                                    text: "›"
                                    color: Theme.accentSoft
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                }
                            }

                            MouseArea {
                                id: itemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: modelData.enabled
                                cursorShape: modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    modelData.triggered();
                                    trayWin.closeRequested();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
