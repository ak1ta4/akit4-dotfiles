import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: calWin

    property var targetScreen: null
    property bool shown: false
    property int activeTab: 0 // 0 = Calendario, 1 = Tareas / Recordatorios

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || calSlide.running)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-calendar-popup"
    WlrLayershell.keyboardFocus: shown && activeTab === 1 ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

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

    // Click anywhere outside closes immediately
    MouseArea {
        anchors.fill: parent
        enabled: calWin.shown
        onClicked: calWin.closeRequested()
    }

    Rectangle {
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: 12
        }
        width: 330
        height: mainCol.implicitHeight + 26
        radius: 14
        clip: true
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        // Absorb clicks inside card
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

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
            id: mainCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 13
            }
            spacing: 10

            // === MADO-STYLE TAB BAR (Calendario | Tareas) ===
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 8
                    color: calWin.activeTab === 0 ? Theme.accentDim : (tab0Mouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: 1
                    border.color: calWin.activeTab === 0 ? Theme.accent : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "󰃭  Calendario"
                        color: calWin.activeTab === 0 ? Theme.accentSoft : Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: calWin.activeTab === 0
                    }

                    MouseArea {
                        id: tab0Mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calWin.activeTab = 0
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 8
                    color: calWin.activeTab === 1 ? Theme.accentDim : (tab1Mouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: 1
                    border.color: calWin.activeTab === 1 ? Theme.accent : Theme.border

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: "󰄬  Tareas"
                            color: calWin.activeTab === 1 ? Theme.accentSoft : Theme.inkMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: calWin.activeTab === 1
                        }

                        Rectangle {
                            visible: SystemService.pendingReminders > 0
                            implicitWidth: badgeTxt.implicitWidth + 8
                            implicitHeight: 15
                            radius: 7
                            color: Theme.accent

                            Text {
                                id: badgeTxt
                                anchors.centerIn: parent
                                text: String(SystemService.pendingReminders)
                                color: Theme.bg
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                    }

                    MouseArea {
                        id: tab1Mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            calWin.activeTab = 1;
                            SystemService.refreshReminders();
                        }
                    }
                }
            }

            // === TAB 0: CALENDAR ===
            ColumnLayout {
                visible: calWin.activeTab === 0
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Rectangle {
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 6
                        color: prevMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        Text { anchors.centerIn: parent; text: "‹"; color: Theme.ink; font.pixelSize: 15 }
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
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 6
                        color: nextMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                        Text { anchors.centerIn: parent; text: "›"; color: Theme.ink; font.pixelSize: 15 }
                        MouseArea {
                            id: nextMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calWin.shiftMonth(1)
                        }
                    }
                }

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

                GridLayout {
                    Layout.fillWidth: true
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
                            implicitHeight: 25
                            radius: 6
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

            // === TAB 1: MADO-STYLE REMINDERS & TASKS ===
            ColumnLayout {
                visible: calWin.activeTab === 1
                Layout.fillWidth: true
                spacing: 8

                // Input row to add a new reminder
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: 8
                        color: Theme.surface
                        border.width: 1
                        border.color: taskInput.activeFocus ? Theme.accent : Theme.border

                        TextInput {
                            id: taskInput
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.ink
                            selectionColor: Theme.accentDim
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            clip: true

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Añadir recordatorio..."
                                color: Theme.inkDim
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                visible: taskInput.text.length === 0
                            }

                            Keys.onReturnPressed: {
                                if (taskInput.text.trim().length > 0) {
                                    SystemService.reminderAction("add", taskInput.text);
                                    taskInput.text = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 30
                        implicitHeight: 30
                        radius: 8
                        color: addMouse.containsMouse ? Theme.accent : Theme.accentDim
                        border.width: 1
                        border.color: Theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "+"
                            color: addMouse.containsMouse ? Theme.bg : Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                            font.bold: true
                        }

                        MouseArea {
                            id: addMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (taskInput.text.trim().length > 0) {
                                    SystemService.reminderAction("add", taskInput.text);
                                    taskInput.text = "";
                                }
                            }
                        }
                    }
                }

                // Empty state
                Text {
                    visible: SystemService.reminders.length === 0
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    topPadding: 14
                    bottomPadding: 14
                    text: "Sin recordatorios pendientes"
                    color: Theme.inkDim
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }

                // Task list
                ColumnLayout {
                    visible: SystemService.reminders.length > 0
                    Layout.fillWidth: true
                    spacing: 5

                    Repeater {
                        model: SystemService.reminders

                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 8
                            color: Theme.surface
                            border.width: 1
                            border.color: modelData.done ? Theme.borderInactive : Theme.border

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 8
                                    rightMargin: 8
                                }
                                spacing: 8

                                // Checkbox
                                Rectangle {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    radius: 5
                                    color: modelData.done ? Theme.accent : Theme.surfaceAlt
                                    border.width: 1
                                    border.color: modelData.done ? Theme.accent : Theme.border

                                    Text {
                                        anchors.centerIn: parent
                                        visible: modelData.done
                                        text: "✓"
                                        color: Theme.bg
                                        font.pixelSize: 10
                                        font.bold: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SystemService.reminderAction("toggle", modelData.id)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.text || ""
                                    color: modelData.done ? Theme.inkDim : Theme.ink
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.strikeout: !!modelData.done
                                    elide: Text.ElideRight

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SystemService.reminderAction("toggle", modelData.id)
                                    }
                                }

                                Text {
                                    text: "×"
                                    color: delMouse.containsMouse ? Theme.danger : Theme.inkDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13

                                    MouseArea {
                                        id: delMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SystemService.reminderAction("remove", modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // === MADO-STYLE NOW PLAYING MEDIA BAR (visible when media active) ===
            Rectangle {
                visible: SystemService.mediaTitle.length > 0
                Layout.fillWidth: true
                implicitHeight: 36
                radius: 9
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 8
                    }
                    spacing: 8

                    Text {
                        text: "󰎆"
                        color: Theme.accent
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                    }

                    Text {
                        Layout.fillWidth: true
                        text: SystemService.mediaTitle
                        color: Theme.ink
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    Text {
                        text: "󰒮"
                        color: prevMedMouse.containsMouse ? Theme.accentSoft : Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        MouseArea {
                            id: prevMedMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemService.mediaCommand("previous")
                        }
                    }

                    Text {
                        text: SystemService.mediaPlaying ? "󰏤" : "󰐊"
                        color: playMedMouse.containsMouse ? Theme.accent : Theme.ink
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        MouseArea {
                            id: playMedMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemService.mediaCommand("play-pause")
                        }
                    }

                    Text {
                        text: "󰒭"
                        color: nextMedMouse.containsMouse ? Theme.accentSoft : Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        MouseArea {
                            id: nextMedMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemService.mediaCommand("next")
                        }
                    }
                }
            }
        }
    }
}
