import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: calWin

    property var targetScreen: null
    property bool shown: false

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || calSlide.running)

    anchors {
        top: true
    }

    margins {
        top: 52
    }

    implicitWidth: 268
    implicitHeight: 248
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-calendar-popup"

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    function monthDays(year, month) {
        const firstDay = new Date(year, month, 1);
        const startWeekday = (firstDay.getDay() + 6) % 7; // Monday = 0
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const cells = [];
        for (let i = 0; i < startWeekday; i++) cells.push(0);
        for (let d = 1; d <= daysInMonth; d++) cells.push(d);
        while (cells.length < 42) cells.push(0);
        return cells;
    }

    function shiftMonth(delta) {
        let m = viewMonth + delta;
        let y = viewYear;
        if (m < 0) { m = 11; y -= 1; }
        if (m > 11) { m = 0; y += 1; }
        viewMonth = m;
        viewYear = y;
    }

    readonly property var monthNames: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]
    readonly property var today: new Date()

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive

        opacity: calWin.shown ? 1.0 : 0.0
        transform: Translate {
            y: calWin.shown ? 0 : -12
            Behavior on y {
                NumberAnimation { id: calSlide; duration: 200; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Header with month nav
            RowLayout {
                Layout.fillWidth: true

                Rectangle {
                    implicitWidth: 22
                    implicitHeight: 22
                    radius: 4
                    color: prevMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    Text { anchors.centerIn: parent; text: "‹"; color: Theme.ink; font.pixelSize: 14 }
                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calWin.shiftMonth(-1)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: calWin.monthNames[calWin.viewMonth] + " " + calWin.viewYear
                    color: Theme.ink
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.bold: true
                }

                Rectangle {
                    implicitWidth: 22
                    implicitHeight: 22
                    radius: 4
                    color: nextMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    Text { anchors.centerIn: parent; text: "›"; color: Theme.ink; font.pixelSize: 14 }
                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calWin.shiftMonth(1)
                    }
                }
            }

            // Weekday labels (Mon-Sun)
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                columnSpacing: 2

                Repeater {
                    model: ["L", "M", "X", "J", "V", "S", "D"]
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Theme.accentSoft
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            // Day grid
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 7
                columnSpacing: 2
                rowSpacing: 2

                Repeater {
                    model: calWin.monthDays(calWin.viewYear, calWin.viewMonth)
                    delegate: Rectangle {
                        required property int modelData
                        readonly property bool isToday: modelData > 0
                            && calWin.viewYear === calWin.today.getFullYear()
                            && calWin.viewMonth === calWin.today.getMonth()
                            && modelData === calWin.today.getDate()

                        Layout.fillWidth: true
                        implicitHeight: 24
                        radius: 4
                        color: isToday ? Theme.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData > 0 ? String(modelData) : ""
                            color: isToday ? Theme.bg : Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: isToday
                        }
                    }
                }
            }
        }
    }
}
