import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

PanelWindow {
    id: hub

    property var targetScreen: null
    property bool shown: false
    property string activeTab: "resumen"
    property bool semesterView: false
    property bool remindersExpanded: false

    signal closeRequested()
    signal displayRequested()
    signal shortcutsRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || hubSlide.running)

    anchors {
        top: true
    }

    margins {
        top: 10
    }

    implicitWidth: 920
    implicitHeight: Math.min(560, Math.max(360, hubCol.implicitHeight + 28))

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "akit4-mado-hub"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [ hub ]
        active: hub.shown
        onCleared: hub.closeRequested()
    }

    // Refresh active tab data every 2s while hub is open
    Timer {
        interval: 2000
        running: hub.shown
        repeat: true
        onTriggered: SystemService.refreshMadoHub(hub.activeTab)
    }

    Timer {
        id: remFocusTimer
        interval: 80
        running: false
        repeat: false
        onTriggered: {
            if (hub.shown && hub.activeTab === "resumen" && !hub.semesterView && !hub.remindersExpanded) {
                remInput.forceActiveFocus();
            }
        }
    }

    onShownChanged: {
        if (shown) {
            hub.semesterView = false;
            hub.remindersExpanded = false;
            SystemService.refreshMadoHub(hub.activeTab);
            if (hub.activeTab === "resumen") remFocusTimer.restart();
        }
    }

    onActiveTabChanged: {
        if (shown) {
            hub.semesterView = false;
            hub.remindersExpanded = false;
            SystemService.refreshMadoHub(hub.activeTab);
            if (hub.activeTab === "resumen") remFocusTimer.restart();
        }
    }

    readonly property var tabs: [
        { id: "resumen", icon: "󰸗", label: "Resumen"  },
        { id: "ia",      icon: "✦",  label: "IA"       },
        { id: "ialocal", icon: "󰚩", label: "IA Local" },
        { id: "sistema", icon: "󰄪", label: "Sistema"  },
        { id: "audio",   icon: "󰕾", label: "Audio"    },
        { id: "red",     icon: "󰈀", label: "Red"      },
        { id: "mado",    icon: "󰒓", label: "Mado"     }
    ]

    // Calendar helpers (Spanish)
    property int calYear: new Date().getFullYear()
    property int calMonth: new Date().getMonth()
    property int todayYear: new Date().getFullYear()
    property int todayMonth: new Date().getMonth()
    property int todayDay: new Date().getDate()
    property string bigTimeStr: Qt.formatDateTime(new Date(), "HH:mm")
    property string fullDateEs: ""

    readonly property var monthNamesEs: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]
    readonly property var dayNamesEs: [
        "Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"
    ]

    function updateClockEs() {
        const now = new Date();
        bigTimeStr = Qt.formatDateTime(now, "HH:mm");
        todayYear = now.getFullYear();
        todayMonth = now.getMonth();
        todayDay = now.getDate();
        fullDateEs = dayNamesEs[now.getDay()] + ", " + now.getDate() + " de " + monthNamesEs[now.getMonth()].toLowerCase();
    }

    function buildMonthCells(y, m) {
        const firstDay = new Date(y, m, 1).getDay();
        const lead = (firstDay + 6) % 7; // Monday = 0
        const daysInMonth = new Date(y, m + 1, 0).getDate();
        const daysInPrev = new Date(y, m, 0).getDate();
        const cells = [];
        for (let i = lead - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, cur: false, today: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                cur: true,
                today: (y === todayYear && m === todayMonth && d === todayDay)
            });
        }
        let nextD = 1;
        while (cells.length < 42) {
            cells.push({ day: nextD++, cur: false, today: false });
        }
        return cells;
    }

    function shiftMonth(delta) {
        let m = calMonth + delta;
        let y = calYear;
        while (m < 0) { m += 12; y -= 1; }
        while (m > 11) { m -= 12; y += 1; }
        calYear = y;
        calMonth = m;
    }

    function resetToday() {
        const now = new Date();
        calYear = now.getFullYear();
        calMonth = now.getMonth();
    }

    Timer {
        interval: 1000
        running: hub.shown
        repeat: true
        onTriggered: hub.updateClockEs()
    }

    Component.onCompleted: updateClockEs()

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 18
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        opacity: hub.shown ? 1.0 : 0.0
        transform: Translate {
            y: hub.shown ? 0 : -14
            Behavior on y {
                NumberAnimation { id: hubSlide; duration: 220; easing.type: Easing.OutExpo }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        Keys.onEscapePressed: hub.closeRequested()

        ColumnLayout {
            id: hubCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 14
            }
            spacing: 12

            // ==================== TOP 7-TAB BAR ====================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Item { Layout.fillWidth: true }

                Repeater {
                    model: hub.tabs

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: hub.activeTab === modelData.id
                        implicitWidth: tabRow.implicitWidth + 20
                        implicitHeight: 32
                        radius: 10
                        color: active
                            ? Theme.accentDim
                            : (tabMouse.containsMouse ? Theme.surfaceHover : "transparent")
                        border.width: 1
                        border.color: active ? Theme.accent : "transparent"

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 6

                            GeminiIcon {
                                visible: modelData.id === "ia"
                                size: 12
                                color: active ? Theme.accentSoft : Theme.inkMuted
                                Layout.alignment: Qt.AlignVCenter
                            }

                            Text {
                                visible: modelData.id !== "ia"
                                text: modelData.icon
                                color: active ? Theme.accentSoft : Theme.inkMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                Layout.alignment: Qt.AlignVCenter
                            }

                            Text {
                                text: modelData.label
                                color: active ? Theme.ink : Theme.inkMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: active
                            }
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hub.activeTab = modelData.id
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            // ==================== TAB 1: RESUMEN ====================
            Item {
                visible: hub.activeTab === "resumen"
                Layout.fillWidth: true
                implicitHeight: hub.semesterView
                    ? semesterCol.implicitHeight
                    : (hub.remindersExpanded ? remExpandedCol.implicitHeight : resumenRow.implicitHeight)

                // --- Normal 3-column Resumen ---
                RowLayout {
                    id: resumenRow
                    visible: !hub.semesterView && !hub.remindersExpanded
                    anchors { left: parent.left; right: parent.right }
                    spacing: 12

                    // Column 1: Clock + Weather + Media
                    Rectangle {
                        Layout.preferredWidth: 270
                        Layout.fillHeight: true
                        implicitHeight: Math.max(350, leftResCol.implicitHeight + 28)
                        radius: 14
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: leftResCol
                            anchors { fill: parent; margins: 14 }
                            spacing: 12

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    text: hub.bigTimeStr
                                    color: Theme.ink
                                    font.family: Theme.fontMono
                                    font.pixelSize: 42
                                    font.bold: true
                                }
                                Text {
                                    text: hub.fullDateEs
                                    color: Theme.inkMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                            }

                            // Weather Card
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 62
                                radius: 11
                                color: Theme.surfaceAlt
                                border.width: 1
                                border.color: Theme.border

                                RowLayout {
                                    anchors { fill: parent; margins: 10 }
                                    spacing: 10

                                    Text {
                                        text: SystemService.weatherIcon
                                        color: Theme.accentSoft
                                        font.family: Theme.fontMono
                                        font.pixelSize: 22
                                    }

                                    Text {
                                        text: SystemService.weatherOk ? (SystemService.weatherTemp + "°") : "--°"
                                        color: Theme.ink
                                        font.family: Theme.fontMono
                                        font.pixelSize: 20
                                        font.bold: true
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            text: (SystemService.weatherDesc || "Clima") + " · " + SystemService.weatherCity
                                            color: Theme.ink
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: SystemService.weatherOk
                                                ? ("Sens. " + SystemService.weatherFeels + "° · " + SystemService.weatherMin + "°/" + SystemService.weatherMax + "° · " + SystemService.weatherHumidity + "%")
                                                : "Pulsa para actualizar"
                                            color: Theme.inkDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemService.refreshWeather(true)
                                }
                            }

                            // Media Now Playing Card
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 132
                                radius: 12
                                color: Theme.surfaceAlt
                                border.width: 1
                                border.color: Theme.border

                                ColumnLayout {
                                    anchors { fill: parent; margins: 12 }
                                    spacing: 10

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            implicitWidth: 46
                                            implicitHeight: 46
                                            radius: 9
                                            color: Theme.surfaceHover
                                            border.width: 1
                                            border.color: Theme.border
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: SystemService.mediaArt
                                                fillMode: Image.PreserveAspectCrop
                                                visible: status === Image.Ready
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: SystemService.mediaArt.length === 0
                                                text: "󰎆"
                                                color: Theme.accent
                                                font.family: Theme.fontMono
                                                font.pixelSize: 20
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                text: SystemService.mediaTitle.length > 0 ? SystemService.mediaTitle : "Sin reproducción"
                                                color: Theme.ink
                                                font.family: Theme.fontSans
                                                font.pixelSize: 12
                                                font.bold: true
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }

                                            Text {
                                                text: SystemService.mediaArtist.length > 0 ? SystemService.mediaArtist : (SystemService.mediaPlayer || "MPRIS")
                                                color: Theme.inkMuted
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }

                                    // Transport controls
                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 14

                                        Rectangle {
                                            implicitWidth: 32; implicitHeight: 32; radius: 16
                                            color: prevM.containsMouse ? Theme.surfaceHover : "transparent"
                                            Text { anchors.centerIn: parent; text: "󰒮"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 14 }
                                            MouseArea { id: prevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.mediaCommand("previous") }
                                        }

                                        Rectangle {
                                            implicitWidth: 38; implicitHeight: 38; radius: 19
                                            color: Theme.accent
                                            Text { anchors.centerIn: parent; text: SystemService.mediaPlaying ? "󰏤" : "󰐊"; color: Theme.bg; font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.mediaCommand("play-pause") }
                                        }

                                        Rectangle {
                                            implicitWidth: 32; implicitHeight: 32; radius: 16
                                            color: nextM.containsMouse ? Theme.surfaceHover : "transparent"
                                            Text { anchors.centerIn: parent; text: "󰒭"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 14 }
                                            MouseArea { id: nextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.mediaCommand("next") }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // Column 2: Interactive Calendar (click title -> 6-month Semester View)
                    Rectangle {
                        Layout.preferredWidth: 300
                        Layout.fillHeight: true
                        implicitHeight: 350
                        radius: 14
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            anchors { fill: parent; margins: 14 }
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true

                                Rectangle {
                                    implicitWidth: calTitleTxt.implicitWidth + 12
                                    implicitHeight: 26
                                    radius: 7
                                    color: calHeadM.containsMouse ? Theme.surfaceHover : "transparent"
                                    Text {
                                        id: calTitleTxt
                                        anchors.centerIn: parent
                                        text: hub.monthNamesEs[hub.calMonth] + " " + hub.calYear
                                        color: Theme.ink
                                        font.family: Theme.fontSans
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: calHeadM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hub.semesterView = true
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    implicitWidth: 26; implicitHeight: 26; radius: 13
                                    color: prevMoM.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                                    border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "‹"; color: Theme.inkMuted; font.pixelSize: 14 }
                                    MouseArea { id: prevMoM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.shiftMonth(-1) }
                                }
                                Rectangle {
                                    implicitWidth: 26; implicitHeight: 26; radius: 13
                                    color: todayMoM.containsMouse ? Theme.accentDim : Theme.surfaceAlt
                                    border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "•"; color: Theme.accentSoft; font.pixelSize: 14 }
                                    MouseArea { id: todayMoM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.resetToday() }
                                }
                                Rectangle {
                                    implicitWidth: 26; implicitHeight: 26; radius: 13
                                    color: nextMoM.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                                    border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "›"; color: Theme.inkMuted; font.pixelSize: 14 }
                                    MouseArea { id: nextMoM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.shiftMonth(1) }
                                }
                            }

                            // Weekday headers
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 7
                                rowSpacing: 4
                                columnSpacing: 2

                                Repeater {
                                    model: ["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"]
                                    delegate: Text {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData
                                        color: Theme.inkDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                    }
                                }

                                Repeater {
                                    model: hub.buildMonthCells(hub.calYear, hub.calMonth)
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: 34
                                        radius: 17
                                        color: modelData.today ? Theme.accent : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: String(modelData.day)
                                            color: modelData.today ? Theme.bg : (modelData.cur ? Theme.ink : Theme.inkDim)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
                                            font.bold: modelData.today
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // Column 3: Recordatorios (with Expand toggle)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        implicitHeight: 350
                        radius: 14
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            anchors { fill: parent; margins: 14 }
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Recordatorios"
                                    color: Theme.ink
                                    font.family: Theme.fontSans
                                    font.pixelSize: 14
                                    font.bold: true
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    implicitWidth: 24; implicitHeight: 22; radius: 7
                                    color: Theme.accentDim
                                    border.width: 1; border.color: Theme.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: String(SystemService.pendingReminders)
                                        color: Theme.accentSoft
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                Rectangle {
                                    implicitWidth: 26; implicitHeight: 26; radius: 8
                                    color: expRemM.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                                    border.width: 1; border.color: Theme.border
                                    Text { anchors.centerIn: parent; text: "󰊓"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    MouseArea { id: expRemM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.remindersExpanded = true }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 6
                                model: SystemService.reminders

                                delegate: Rectangle {
                                    required property var modelData
                                    width: ListView.view.width
                                    implicitHeight: 38
                                    radius: 9
                                    color: Theme.surfaceAlt
                                    border.width: 1
                                    border.color: Theme.border

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                                        spacing: 8

                                        Rectangle {
                                            implicitWidth: 16; implicitHeight: 16; radius: 4
                                            color: modelData.done ? Theme.accent : "transparent"
                                            border.width: 1.5; border.color: modelData.done ? Theme.accent : Theme.inkMuted
                                            Text { anchors.centerIn: parent; visible: !!modelData.done; text: "✓"; color: Theme.bg; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.reminderAction("toggle", modelData.id) }
                                        }

                                        Text {
                                            text: String(modelData.text || "")
                                            color: modelData.done ? Theme.inkDim : Theme.ink
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                            font.strikeout: !!modelData.done
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: "✕"
                                            color: delM.containsMouse ? Theme.danger : Theme.inkDim
                                            font.pixelSize: 11
                                            MouseArea { id: delM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.reminderAction("delete", modelData.id) }
                                        }
                                    }
                                }
                            }

                            // Add reminder input
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: 9
                                    color: Theme.surfaceAlt
                                    border.width: 1
                                    border.color: remInput.activeFocus ? Theme.accent : Theme.border

                                    TextInput {
                                        id: remInput
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Theme.ink
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        clip: true
                                        onAccepted: {
                                            if (text.trim().length > 0) {
                                                SystemService.reminderAction("add", text.trim());
                                                text = "";
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: remInput.text.length === 0
                                            text: "Nuevo recordatorio..."
                                            color: Theme.inkDim
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                        }
                                    }
                                }

                                Rectangle {
                                    implicitWidth: 34; implicitHeight: 34; radius: 9
                                    color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "+"; color: Theme.bg; font.pixelSize: 18; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (remInput.text.trim().length > 0) {
                                                SystemService.reminderAction("add", remInput.text.trim());
                                                remInput.text = "";
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --- 6-Month Semester Calendar View (Mado 00:06-00:10) ---
                ColumnLayout {
                    id: semesterCol
                    visible: hub.semesterView
                    anchors { left: parent.left; right: parent.right }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: {
                                const endM = (hub.calMonth + 5) % 12;
                                const endY = hub.calYear + Math.floor((hub.calMonth + 5) / 12);
                                return hub.monthNamesEs[hub.calMonth] + " " + hub.calYear + " — " + hub.monthNamesEs[endM] + " " + endY;
                            }
                            color: Theme.ink
                            font.family: Theme.fontSans
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: 50; implicitHeight: 26; radius: 8
                            color: Theme.accentDim; border.width: 1; border.color: Theme.accent
                            Text { anchors.centerIn: parent; text: "Hoy"; color: Theme.accentSoft; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hub.resetToday() }
                        }
                        Rectangle {
                            implicitWidth: 26; implicitHeight: 26; radius: 8
                            color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                            Text { anchors.centerIn: parent; text: "‹"; color: Theme.ink; font.pixelSize: 14 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hub.shiftMonth(-6) }
                        }
                        Rectangle {
                            implicitWidth: 26; implicitHeight: 26; radius: 8
                            color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                            Text { anchors.centerIn: parent; text: "›"; color: Theme.ink; font.pixelSize: 14 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hub.shiftMonth(6) }
                        }
                        Rectangle {
                            implicitWidth: 68; implicitHeight: 26; radius: 8
                            color: Theme.surfaceHover; border.width: 1; border.color: Theme.border
                            Text { anchors.centerIn: parent; text: "Volver"; color: Theme.ink; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hub.semesterView = false }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 10

                        Repeater {
                            model: 6
                            delegate: Rectangle {
                                required property int index
                                readonly property int mVal: (hub.calMonth + index) % 12
                                readonly property int yVal: hub.calYear + Math.floor((hub.calMonth + index) / 12)
                                Layout.fillWidth: true
                                implicitHeight: 162
                                radius: 12
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.border

                                ColumnLayout {
                                    anchors { fill: parent; margins: 10 }
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: hub.monthNamesEs[mVal]; color: Theme.ink; font.pixelSize: 12; font.bold: true }
                                        Item { Layout.fillWidth: true }
                                        Text { text: String(yVal); color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 7
                                        rowSpacing: 1
                                        columnSpacing: 1
                                        Repeater {
                                            model: hub.buildMonthCells(yVal, mVal)
                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                implicitHeight: 18
                                                radius: 9
                                                color: modelData.today ? Theme.accent : "transparent"
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(modelData.day)
                                                    color: modelData.today ? Theme.bg : (modelData.cur ? Theme.ink : Theme.inkDim)
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    font.bold: modelData.today
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --- Expanded Full-Width Reminders View (Mado 00:14) ---
                ColumnLayout {
                    id: remExpandedCol
                    visible: hub.remindersExpanded
                    anchors { left: parent.left; right: parent.right }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Recordatorios"; color: Theme.ink; font.pixelSize: 16; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: 68; implicitHeight: 26; radius: 8
                            color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                            Text { anchors.centerIn: parent; text: "Contraer"; color: Theme.ink; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hub.remindersExpanded = false }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        implicitHeight: 260
                        clip: true
                        spacing: 6
                        model: SystemService.reminders
                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            implicitHeight: 40
                            radius: 10
                            color: Theme.surface
                            border.width: 1; border.color: Theme.border
                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                spacing: 10
                                Rectangle {
                                    implicitWidth: 16; implicitHeight: 16; radius: 4
                                    color: modelData.done ? Theme.accent : "transparent"
                                    border.width: 1.5; border.color: modelData.done ? Theme.accent : Theme.inkMuted
                                    Text { anchors.centerIn: parent; visible: !!modelData.done; text: "✓"; color: Theme.bg; font.pixelSize: 10; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.reminderAction("toggle", modelData.id) }
                                }
                                Text {
                                    text: String(modelData.text || "")
                                    color: modelData.done ? Theme.inkDim : Theme.ink
                                    font.pixelSize: 13
                                    font.strikeout: !!modelData.done
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: "✕"
                                    color: Theme.inkDim
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.reminderAction("delete", modelData.id) }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 10
                            color: Theme.surfaceAlt
                            border.width: 1; border.color: remExpInput.activeFocus ? Theme.accent : Theme.border
                            TextInput {
                                id: remExpInput
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.ink
                                font.pixelSize: 13
                                onAccepted: {
                                    if (text.trim().length > 0) {
                                        SystemService.reminderAction("add", text.trim());
                                        text = "";
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: remExpInput.text.length === 0
                                    text: "Escribe tu recordatorio completo aquí... (Enter para guardar)"
                                    color: Theme.inkDim
                                    font.pixelSize: 12
                                }
                            }
                        }
                        Rectangle {
                            implicitWidth: 40; implicitHeight: 40; radius: 10
                            color: Theme.accent
                            Text { anchors.centerIn: parent; text: "+"; color: Theme.bg; font.pixelSize: 20; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (remExpInput.text.trim().length > 0) {
                                        SystemService.reminderAction("add", remExpInput.text.trim());
                                        remExpInput.text = "";
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== TAB 2: IA (Antigravity + OpenCode Go) ====================
            RowLayout {
                visible: hub.activeTab === "ia"
                Layout.fillWidth: true
                spacing: 12

                // Antigravity Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 356
                    radius: 14
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        anchors { fill: parent; margins: 18 }
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Rectangle { width: 8; height: 8; radius: 4; color: SystemService.quotaOk ? Theme.ok : Theme.accent; Layout.alignment: Qt.AlignVCenter }
                            GeminiIcon { size: 14; color: Theme.accent; Layout.alignment: Qt.AlignVCenter }
                            Text { text: "Antigravity"; color: Theme.ink; font.pixelSize: 15; font.bold: true; Layout.alignment: Qt.AlignVCenter }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                implicitWidth: 28; implicitHeight: 24; radius: 7
                                color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                                Text { anchors.centerIn: parent; text: "󰑐"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.refreshQuota(true) }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 42

                            ColumnLayout {
                                spacing: 6
                                Text { Layout.alignment: Qt.AlignHCenter; text: "SEMANAL · 7D"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                RingGauge {
                                    Layout.alignment: Qt.AlignHCenter
                                    size: 108
                                    value: Math.max(0, SystemService.quotaWeeklyPct)
                                    ringColor: SystemService.quotaWeeklyPct >= 90 ? Theme.danger : Theme.accent
                                }
                            }

                            ColumnLayout {
                                spacing: 6
                                Text { Layout.alignment: Qt.AlignHCenter; text: "5 HORAS · 5H"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                RingGauge {
                                    Layout.alignment: Qt.AlignHCenter
                                    size: 108
                                    value: Math.max(0, SystemService.quota5hPct)
                                    ringColor: SystemService.quota5hPct >= 90 ? Theme.danger : Theme.accentSoft
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                        // Detailed consumption bars (7d + 5h)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 9

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Rectangle { width: 10; height: 3; radius: 1.5; color: Theme.accent }
                                Text { text: "7d"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 26 }
                                Rectangle {
                                    Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(100, SystemService.quotaWeeklyPct)) / 100
                                        height: parent.height; radius: 3
                                        color: SystemService.quotaWeeklyPct >= 90 ? Theme.danger : (SystemService.quotaWeeklyPct >= 70 ? Theme.warn : Theme.accent)
                                    }
                                }
                                Text {
                                    text: SystemService.quotaWeeklyPct >= 0 ? (SystemService.quotaWeeklyPct + "%") : "--"
                                    color: SystemService.quotaWeeklyPct >= 90 ? Theme.danger : (SystemService.quotaWeeklyPct >= 70 ? Theme.warn : Theme.ink)
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                    Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Rectangle { width: 10; height: 3; radius: 1.5; color: Theme.accentSoft }
                                Text { text: "5h"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 26 }
                                Rectangle {
                                    Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(100, SystemService.quota5hPct)) / 100
                                        height: parent.height; radius: 3
                                        color: SystemService.quota5hPct >= 90 ? Theme.danger : Theme.accentSoft
                                    }
                                }
                                Text {
                                    text: SystemService.quota5hPct >= 0 ? (SystemService.quota5hPct + "%") : "--"
                                    color: SystemService.quota5hPct >= 90 ? Theme.danger : Theme.ink
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                    Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                // OpenCode Go Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 356
                    radius: 14
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        anchors { fill: parent; margins: 18 }
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Rectangle { width: 8; height: 8; radius: 4; color: SystemService.opencodeOk ? Theme.ok : Theme.warn }
                            Text { text: "󰚩"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 13 }
                            Text { text: "OpenCode Go"; color: Theme.ink; font.pixelSize: 15; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                implicitWidth: 28; implicitHeight: 24; radius: 7
                                color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                                Text { anchors.centerIn: parent; text: "󰑐"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.refreshOpencode(true) }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 42

                            ColumnLayout {
                                spacing: 6
                                Text { Layout.alignment: Qt.AlignHCenter; text: "SEMANAL · 7D"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                RingGauge {
                                    Layout.alignment: Qt.AlignHCenter
                                    size: 108
                                    value: Math.max(0, SystemService.opencode7dPct)
                                    ringColor: SystemService.opencode7dPct >= 90 ? Theme.danger : Theme.accent
                                }
                            }

                            ColumnLayout {
                                spacing: 6
                                Text { Layout.alignment: Qt.AlignHCenter; text: "5 HORAS · 5H"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                RingGauge {
                                    Layout.alignment: Qt.AlignHCenter
                                    size: 108
                                    value: Math.max(0, SystemService.opencode5hPct)
                                    ringColor: SystemService.opencode5hPct >= 90 ? Theme.danger : Theme.accentSoft
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                        // Detailed consumption bars (5h + 7d + 30d)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Rectangle { width: 10; height: 3; radius: 1.5; color: Theme.accentSoft }
                                Text { text: "5h"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 26 }
                                Rectangle {
                                    Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(100, SystemService.opencode5hPct)) / 100
                                        height: parent.height; radius: 3
                                        color: SystemService.opencode5hPct >= 90 ? Theme.danger : Theme.accentSoft
                                    }
                                }
                                Text {
                                    text: SystemService.opencode5hPct >= 0 ? (SystemService.opencode5hPct + "%") : "--"
                                    color: SystemService.opencode5hPct >= 90 ? Theme.danger : Theme.ink
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                    Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Rectangle { width: 10; height: 3; radius: 1.5; color: Theme.accent }
                                Text { text: "7d"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 26 }
                                Rectangle {
                                    Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(100, SystemService.opencode7dPct)) / 100
                                        height: parent.height; radius: 3
                                        color: SystemService.opencode7dPct >= 90 ? Theme.danger : Theme.accent
                                    }
                                }
                                Text {
                                    text: SystemService.opencode7dPct >= 0 ? (SystemService.opencode7dPct + "%") : "--"
                                    color: SystemService.opencode7dPct >= 90 ? Theme.danger : Theme.ink
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                    Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Rectangle { width: 10; height: 3; radius: 1.5; color: SystemService.opencode30dPct >= 90 ? Theme.danger : Theme.warn }
                                Text { text: "30d"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 26 }
                                Rectangle {
                                    Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(100, SystemService.opencode30dPct)) / 100
                                        height: parent.height; radius: 3
                                        color: SystemService.opencode30dPct >= 90 ? Theme.danger : Theme.warn
                                    }
                                }
                                Text {
                                    text: SystemService.opencode30dPct >= 0 ? (SystemService.opencode30dPct + "%") : "--"
                                    color: SystemService.opencode30dPct >= 90 ? Theme.danger : Theme.ink
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                    Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // ==================== TAB 3: IA LOCAL (Tintero) ====================
            ColumnLayout {
                visible: hub.activeTab === "ialocal"
                Layout.fillWidth: true
                spacing: 12

                // Status & Power Toggle Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 74
                    radius: 14
                    color: Theme.surface
                    border.width: 1
                    border.color: SystemService.tinteroActive ? Theme.ok : Theme.border

                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        spacing: 12

                        Rectangle {
                            implicitWidth: 42; implicitHeight: 42; radius: 11
                            color: SystemService.tinteroActive ? Theme.accentDim : Theme.surfaceAlt
                            border.width: 1; border.color: SystemService.tinteroActive ? Theme.accent : Theme.border
                            Text { anchors.centerIn: parent; text: "󰚩"; color: SystemService.tinteroActive ? Theme.accentSoft : Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 20 }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: SystemService.tinteroActive ? "Activo" : "En espera"
                                color: SystemService.tinteroActive ? Theme.ok : Theme.ink
                                font.pixelSize: 15; font.bold: true
                            }
                            Text {
                                text: SystemService.tinteroModel + " · " + (SystemService.gpuVramUsedMb / 1024).toFixed(1) + " / " + (SystemService.gpuVramTotalMb / 1024).toFixed(0) + " GB VRAM"
                                color: Theme.inkMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                            }
                        }

                        // Switch
                        Rectangle {
                            implicitWidth: 48; implicitHeight: 26; radius: 13
                            color: SystemService.tinteroActive ? Theme.accent : Theme.surfaceHover
                            border.width: 1; border.color: SystemService.tinteroActive ? Theme.accent : Theme.border
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 20; height: 20; radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                x: SystemService.tinteroActive ? 25 : 3
                                color: SystemService.tinteroActive ? Theme.bg : Theme.inkMuted
                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemService.toggleTintero()
                            }
                        }
                    }
                }

                // Model selector pills
                RowLayout {
                    spacing: 8
                    Repeater {
                        model: [
                            { id: "q4",   label: "Tintero Q4" },
                            { id: "iq3",  label: "Tintero IQ3 Turbo" },
                            { id: "cyber",label: "Qwen4 Cyber" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: SystemService.tinteroProfile === modelData.id
                            implicitWidth: mLbl.implicitWidth + 24
                            implicitHeight: 32
                            radius: 9
                            color: sel ? Theme.accentDim : Theme.surface
                            border.width: 1; border.color: sel ? Theme.accent : Theme.border
                            Text { id: mLbl; anchors.centerIn: parent; text: modelData.label; color: sel ? Theme.accentSoft : Theme.inkMuted; font.pixelSize: 12; font.bold: sel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.setTinteroModel(modelData.id) }
                        }
                    }
                }

                // Prefill + Generation Telemetry Cards with Live Sparkline Graphs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // PREFILL Card + Live Sparkline
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 164
                        radius: 14
                        color: Theme.surface
                        border.width: 1; border.color: Theme.border
                        ColumnLayout {
                            anchors { fill: parent; margins: 14 }
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "PREFILL"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 11 }
                                Item { Layout.fillWidth: true }
                                Text { text: "Prompt processing"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                            RowLayout {
                                spacing: 6
                                Text { text: SystemService.tinteroPromptTps; color: Theme.ok; font.family: Theme.fontMono; font.pixelSize: 28; font.bold: true }
                                Text { text: "tok/s"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 12; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 4 }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: Theme.surfaceAlt
                                border.width: 1; border.color: Theme.border
                                clip: true

                                Canvas {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    property var series: SystemService.tinteroPrefillHist
                                    property color lineCol: Theme.ok
                                    property color gridCol: Theme.border
                                    onSeriesChanged: requestPaint()
                                    onLineColChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.strokeStyle = gridCol;
                                        ctx.lineWidth = 1;
                                        for (let g = 1; g <= 2; g++) {
                                            const gy = Math.round((height / 3) * g) + 0.5;
                                            ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke();
                                        }
                                        if (!series || series.length === 0) return;
                                        let maxVal = 20;
                                        for (let i = 0; i < series.length; i++) if (series[i] > maxVal) maxVal = series[i];
                                        maxVal *= 1.15;
                                        const pts = series.length === 1 ? [series[0], series[0]] : series;
                                        const stepX = width / Math.max(1, pts.length - 1);
                                        ctx.beginPath();
                                        for (let i = 0; i < pts.length; i++) {
                                            const x = i * stepX;
                                            const y = height - Math.max(2, (pts[i] / maxVal) * (height - 4));
                                            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                                        }
                                        ctx.strokeStyle = lineCol;
                                        ctx.lineWidth = 1.8;
                                        ctx.stroke();
                                        ctx.lineTo(width, height);
                                        ctx.lineTo(0, height);
                                        ctx.closePath();
                                        ctx.fillStyle = Qt.rgba(lineCol.r, lineCol.g, lineCol.b, 0.18);
                                        ctx.fill();
                                    }
                                }
                            }
                        }
                    }

                    // GENERATION Card + Live Sparkline
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 164
                        radius: 14
                        color: Theme.surface
                        border.width: 1; border.color: SystemService.tinteroBusy ? Theme.accent : Theme.border
                        ColumnLayout {
                            anchors { fill: parent; margins: 14 }
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "GENERATION"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 11 }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "MTP " + SystemService.tinteroMtpPct + "% · " + SystemService.gpuTempC + "°C · " + SystemService.gpuPowerW + "W"
                                    color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10
                                }
                            }
                            RowLayout {
                                spacing: 6
                                Text { text: SystemService.tinteroGenTps; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 28; font.bold: true }
                                Text { text: "tok/s"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 12; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 4 }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: Theme.surfaceAlt
                                border.width: 1; border.color: Theme.border
                                clip: true

                                Canvas {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    property var series: SystemService.tinteroGenHist
                                    property color lineCol: Theme.accent
                                    property color gridCol: Theme.border
                                    onSeriesChanged: requestPaint()
                                    onLineColChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.strokeStyle = gridCol;
                                        ctx.lineWidth = 1;
                                        for (let g = 1; g <= 2; g++) {
                                            const gy = Math.round((height / 3) * g) + 0.5;
                                            ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke();
                                        }
                                        if (!series || series.length === 0) return;
                                        let maxVal = 10;
                                        for (let i = 0; i < series.length; i++) if (series[i] > maxVal) maxVal = series[i];
                                        maxVal *= 1.15;
                                        const pts = series.length === 1 ? [series[0], series[0]] : series;
                                        const stepX = width / Math.max(1, pts.length - 1);
                                        ctx.beginPath();
                                        for (let i = 0; i < pts.length; i++) {
                                            const x = i * stepX;
                                            const y = height - Math.max(2, (pts[i] / maxVal) * (height - 4));
                                            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                                        }
                                        ctx.strokeStyle = lineCol;
                                        ctx.lineWidth = 1.8;
                                        ctx.stroke();
                                        ctx.lineTo(width, height);
                                        ctx.lineTo(0, height);
                                        ctx.closePath();
                                        ctx.fillStyle = Qt.rgba(lineCol.r, lineCol.g, lineCol.b, 0.22);
                                        ctx.fill();
                                    }
                                }
                            }
                        }
                    }
                }

                // API Footer
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: 10
                    color: Theme.surface
                    border.width: 1; border.color: Theme.border
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                        Text { text: "API"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 11 }
                        Item { Layout.fillWidth: true }
                        Text { text: "127.0.0.1:" + SystemService.tinteroPort + "/v1"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                    }
                }
            }

            // ==================== TAB 4: SISTEMA ====================
            ColumnLayout {
                visible: hub.activeTab === "sistema"
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Rectangle { width: 7; height: 7; radius: 4; color: Theme.accent }
                    Text { text: "SISTEMA"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Text { text: "activo " + SystemService.uptimeStr; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11 }
                    Rectangle {
                        implicitWidth: 64; implicitHeight: 26; radius: 8
                        color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                        Text { anchors.centerIn: parent; text: "btop"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 11 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { hub.closeRequested(); Quickshell.execDetached(["kitty", "-e", "btop"]); }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // CPU + RAM Card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 170
                        radius: 14
                        color: Theme.surface
                        border.width: 1; border.color: Theme.border
                        ColumnLayout {
                            anchors { fill: parent; margins: 16 }
                            spacing: 10
                            RowLayout {
                                spacing: 8
                                Text { text: "CPU"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                                Text { text: SystemService.cpuModel; color: Theme.inkMuted; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            RowLayout {
                                spacing: 18
                                RingGauge { size: 78; strokeWidth: 6; value: SystemService.cpuPct; sublabel: ""; ringColor: Theme.accent }
                                ColumnLayout {
                                    spacing: 2
                                    Text { text: "HILOS"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                    Text { text: String(SystemService.cpuThreads); color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 22; font.bold: true }
                                    Text { text: SystemService.cpuPct < 20 ? "reposo óptimo" : "carga activa"; color: Theme.inkDim; font.pixelSize: 11 }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "RAM"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11 }
                                Item { Layout.fillWidth: true }
                                Text { text: SystemService.ramUsedGb.toFixed(1) + " / " + SystemService.ramTotalGb.toFixed(0) + " GB"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 11 }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                Rectangle { width: parent.width * Math.min(100, SystemService.ramPct) / 100; height: parent.height; radius: 3; color: Theme.accent }
                            }
                        }
                    }

                    // GPU + VRAM Card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 170
                        radius: 14
                        color: Theme.surface
                        border.width: 1; border.color: Theme.border
                        ColumnLayout {
                            anchors { fill: parent; margins: 16 }
                            spacing: 10
                            RowLayout {
                                spacing: 8
                                Text { text: "GPU"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                                Text { text: SystemService.gpuName; color: Theme.inkMuted; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            RowLayout {
                                spacing: 18
                                RingGauge { size: 78; strokeWidth: 6; value: SystemService.gpuUtilPct; sublabel: ""; ringColor: Theme.accentSoft }
                                ColumnLayout {
                                    spacing: 2
                                    Text { text: "TEMP"; color: Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                    Text { text: SystemService.gpuTempC + "°C"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 22; font.bold: true }
                                    Text { text: SystemService.gpuPowerW + "W · VRAM activa"; color: Theme.inkDim; font.pixelSize: 11 }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "VRAM"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11 }
                                Item { Layout.fillWidth: true }
                                Text { text: (SystemService.gpuVramUsedMb / 1024).toFixed(1) + " / " + (SystemService.gpuVramTotalMb / 1024).toFixed(0) + " GB"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 11 }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                Rectangle { width: parent.width * Math.min(100, SystemService.gpuVramPct) / 100; height: parent.height; radius: 3; color: SystemService.gpuVramPct >= 85 ? Theme.danger : Theme.accent }
                            }
                        }
                    }
                }

                // Disks Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(58, disksCol.implicitHeight + 24)
                    radius: 14
                    color: Theme.surface
                    border.width: 1; border.color: Theme.border
                    ColumnLayout {
                        id: disksCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                        spacing: 8

                        Repeater {
                            model: SystemService.disks
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 12
                                Text { text: modelData.label; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 12; Layout.preferredWidth: 72; elide: Text.ElideRight }
                                Rectangle {
                                    Layout.fillWidth: true; height: 6; radius: 3; color: Theme.surfaceHover
                                    Rectangle { width: parent.width * Math.min(100, modelData.pct) / 100; height: parent.height; radius: 3; color: modelData.pct >= 85 ? Theme.danger : Theme.accent }
                                }
                                Text { text: modelData.used_gb + " / " + modelData.total_gb + " GB"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 110; horizontalAlignment: Text.AlignRight }
                            }
                        }
                    }
                }
            }

            // ==================== TAB 5: AUDIO (PipeWire Sinks + Per-App Mixer) ====================
            ColumnLayout {
                visible: hub.activeTab === "audio"
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Rectangle { width: 7; height: 7; radius: 4; color: Theme.accent }
                    Text { text: "AUDIO"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        implicitWidth: 118; implicitHeight: 28; radius: 8
                        color: Theme.surfaceAlt; border.width: 1; border.color: Theme.border
                        Text { anchors.centerIn: parent; text: "Cambiar salida"; color: Theme.ink; font.pixelSize: 11 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { SystemService.audioCommand("cycle"); SystemService.refreshAudioMixer(); }
                        }
                    }
                }

                // Master Volume + Sink Pills
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: masterCol.implicitHeight + 24
                    radius: 14
                    color: Theme.surface
                    border.width: 1; border.color: Theme.border
                    ColumnLayout {
                        id: masterCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            Rectangle {
                                implicitWidth: 34; implicitHeight: 34; radius: 17
                                color: SystemService.audioMuted ? Theme.danger : Theme.accent
                                Text { anchors.centerIn: parent; text: SystemService.audioMuted ? "󰖁" : "󰕾"; color: Theme.bg; font.family: Theme.fontMono; font.pixelSize: 16 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { SystemService.audioCommand("mute"); SystemService.refreshAudioMixer(); } }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: SystemService.audioMasterDesc; color: Theme.ink; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: SystemService.audioVolume + "%"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                }
                                // Clickable master volume bar
                                Rectangle {
                                    id: masterBar
                                    Layout.fillWidth: true; height: 8; radius: 4; color: Theme.surfaceHover
                                    Rectangle { width: parent.width * Math.min(100, SystemService.audioVolume) / 100; height: parent.height; radius: 4; color: SystemService.audioMuted ? Theme.danger : Theme.accent }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: m => SystemService.setAudioMaster(Math.round((m.x / width) * 100))
                                        onPositionChanged: m => { if (pressed) SystemService.setAudioMaster(Math.round((m.x / width) * 100)); }
                                    }
                                }
                            }
                        }

                        // Output sink pills
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: SystemService.audioSinks
                                delegate: Rectangle {
                                    required property var modelData
                                    implicitWidth: sinkLbl.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 8
                                    color: modelData.active ? Theme.accentDim : Theme.surfaceAlt
                                    border.width: 1; border.color: modelData.active ? Theme.accent : Theme.border
                                    Text { id: sinkLbl; anchors.centerIn: parent; text: modelData.desc; color: modelData.active ? Theme.accentSoft : Theme.inkMuted; font.pixelSize: 11; font.bold: modelData.active }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.setAudioSink(modelData.name) }
                                }
                            }
                        }
                    }
                }

                // Per-App Mixer (Mezclador)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.min(200, Math.max(84, mixerCol.implicitHeight + 24))
                    radius: 14
                    color: Theme.surface
                    border.width: 1; border.color: Theme.border
                    ColumnLayout {
                        id: mixerCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                        spacing: 8

                        Text { text: "Mezclador"; color: Theme.inkMuted; font.pixelSize: 12; font.bold: true }

                        Text {
                            visible: SystemService.audioApps.length === 0
                            text: "No hay aplicaciones reproduciendo audio ahora mismo."
                            color: Theme.inkDim
                            font.pixelSize: 12
                        }

                        Repeater {
                            model: SystemService.audioApps
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 10
                                Rectangle {
                                    implicitWidth: 24; implicitHeight: 24; radius: 7
                                    color: modelData.muted ? Theme.danger : Theme.surfaceAlt
                                    Text { anchors.centerIn: parent; text: modelData.muted ? "󰖁" : "󰎆"; color: modelData.muted ? Theme.bg : Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.muteApp(modelData.id) }
                                }
                                Text { text: modelData.name; color: Theme.ink; font.pixelSize: 12; Layout.preferredWidth: 130; elide: Text.ElideRight }
                                Rectangle {
                                    Layout.fillWidth: true; height: 7; radius: 3.5; color: Theme.surfaceHover
                                    Rectangle { width: parent.width * Math.min(100, modelData.volume) / 100; height: parent.height; radius: 3.5; color: modelData.muted ? Theme.inkDim : Theme.accent }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: m => SystemService.setAppVolume(modelData.id, Math.round((m.x / width) * 100))
                                        onPositionChanged: m => { if (pressed) SystemService.setAppVolume(modelData.id, Math.round((m.x / width) * 100)); }
                                    }
                                }
                                Text { text: modelData.volume + "%"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 38; horizontalAlignment: Text.AlignRight }
                            }
                        }
                    }
                }
            }

            // ==================== TAB 6: RED ====================
            ColumnLayout {
                visible: hub.activeTab === "red"
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    spacing: 8
                    Rectangle { width: 7; height: 7; radius: 4; color: SystemService.netOnline ? Theme.ok : Theme.danger }
                    Text { text: "RED Y CONECTIVIDAD"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 74
                    radius: 14
                    color: Theme.surface
                    border.width: 1; border.color: Theme.border
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        spacing: 14
                        Rectangle {
                            implicitWidth: 40; implicitHeight: 40; radius: 20
                            color: SystemService.netOnline ? Qt.rgba(Theme.ok.r, Theme.ok.g, Theme.ok.b, 0.2) : Theme.surfaceAlt
                            Text { anchors.centerIn: parent; text: SystemService.netKind === "wifi" ? "󰖩" : "󰈀"; color: SystemService.netOnline ? Theme.ok : Theme.inkDim; font.family: Theme.fontMono; font.pixelSize: 18 }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: SystemService.netTitle; color: Theme.ink; font.pixelSize: 14; font.bold: true }
                            Text {
                                text: (SystemService.netIp || "Sin IP") + (SystemService.netSpeed.length > 0 ? (" · " + SystemService.netSpeed) : "")
                                color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11
                            }
                        }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "↓ " + SystemService.netRx; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 11; horizontalAlignment: Text.AlignRight }
                            Text { text: "↑ " + SystemService.netTx; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 11; horizontalAlignment: Text.AlignRight }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 10
                    columnSpacing: 10

                    // Tailscale card
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 54; radius: 12
                        color: SystemService.tailscaleUp ? Theme.accentDim : Theme.surface
                        border.width: 1; border.color: SystemService.tailscaleUp ? Theme.accent : Theme.border
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                            spacing: 10
                            Text { text: "󰒍"; color: SystemService.tailscaleUp ? Theme.ok : Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 16 }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text { text: "VPN / Tailscale"; color: Theme.ink; font.pixelSize: 13; font.bold: true }
                                Text { text: SystemService.tailscaleUp ? ("Conectado · " + SystemService.tailscaleIp) : "Desconectado"; color: Theme.inkMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.toggleTailscale() }
                    }

                    // NetworkManager TUI
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 54; radius: 12
                        color: nmM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                            spacing: 10
                            Text { text: "󰖩"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 16 }
                            Text { text: "Wi-Fi y Redes (nmtui)"; color: Theme.ink; font.pixelSize: 13; font.bold: true; Layout.fillWidth: true }
                        }
                        MouseArea { id: nmM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { hub.closeRequested(); Quickshell.execDetached(["kitty", "-e", "nmtui"]); } }
                    }

                    // Bluetooth
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 54; radius: 12
                        color: btM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                            spacing: 10
                            Text { text: "󰂯"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 16 }
                            Text { text: "Bluetooth"; color: Theme.ink; font.pixelSize: 13; font.bold: true; Layout.fillWidth: true }
                        }
                        MouseArea { id: btM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { hub.closeRequested(); Quickshell.execDetached(["kitty", "-e", "bluetoothctl"]); } }
                    }

                    // Homelab SSH shortcut
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 54; radius: 12
                        color: hlM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                            spacing: 10
                            Text { text: "󰣀"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 16 }
                            Text { text: "Consola Homelab (SSH)"; color: Theme.ink; font.pixelSize: 13; font.bold: true; Layout.fillWidth: true }
                        }
                        MouseArea { id: hlM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { hub.closeRequested(); Quickshell.execDetached(["kitty", "-e", "ssh", "homelab"]); } }
                    }
                }
            }

            // ==================== TAB 7: MADO (Entorno & Controles) ====================
            ColumnLayout {
                visible: hub.activeTab === "mado"
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    spacing: 8
                    Rectangle { width: 7; height: 7; radius: 4; color: Theme.accent }
                    Text { text: "ENTORNO MADO · ARCH LINUX"; color: Theme.ink; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                }

                // Game Mode Toggle Row
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 60; radius: 12
                    color: Theme.surface; border.width: 1; border.color: SystemService.gameModeEnabled ? Theme.accent : Theme.border
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: "Modo Juego"; color: Theme.ink; font.pixelSize: 13; font.bold: true }
                            Text { text: "Desactiva animaciones, blur y gaps de Hyprland para máximos FPS"; color: Theme.inkMuted; font.pixelSize: 11 }
                        }
                        Rectangle {
                            implicitWidth: 48; implicitHeight: 26; radius: 13
                            color: SystemService.gameModeEnabled ? Theme.accent : Theme.surfaceHover
                            Rectangle {
                                width: 20; height: 20; radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                x: SystemService.gameModeEnabled ? 25 : 3
                                color: SystemService.gameModeEnabled ? Theme.bg : Theme.inkMuted
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemService.toggleGameMode() }
                        }
                    }
                }

                // Theme Row
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 60; radius: 12
                    color: Theme.surface; border.width: 1; border.color: Theme.border
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: "Tema OLED activo"; color: Theme.ink; font.pixelSize: 13; font.bold: true }
                            Text { text: Theme.label + " (" + Theme.kanji + ")"; color: Theme.inkMuted; font.pixelSize: 11 }
                        }
                        Rectangle {
                            implicitWidth: 116; implicitHeight: 30; radius: 9
                            color: Theme.accentDim; border.width: 1; border.color: Theme.accent
                            Text { anchors.centerIn: parent; text: "Cambiar tema"; color: Theme.accentSoft; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.cycleNext() }
                        }
                    }
                }

                // Quick action buttons grid
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 10
                    columnSpacing: 10

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 46; radius: 11
                        color: wpM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors.centerIn: parent; spacing: 8
                            Text { text: "󰸉"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 15 }
                            Text { text: "Siguiente fondo de pantalla"; color: Theme.ink; font.pixelSize: 12; font.bold: true }
                        }
                        MouseArea { id: wpM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached([SystemService.binDir + "/wallpaper-next.sh"]) }
                    }

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 46; radius: 11
                        color: brM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors.centerIn: parent; spacing: 8
                            Text { text: "󰃠"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 15 }
                            Text { text: "Brillo de monitores"; color: Theme.ink; font.pixelSize: 12; font.bold: true }
                        }
                        MouseArea { id: brM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.displayRequested() }
                    }

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 46; radius: 11
                        color: shM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors.centerIn: parent; spacing: 8
                            Text { text: "󰌌"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 15 }
                            Text { text: "Atajos de teclado"; color: Theme.ink; font.pixelSize: 12; font.bold: true }
                        }
                        MouseArea { id: shM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.shortcutsRequested() }
                    }

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 46; radius: 11
                        color: rlM.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors.centerIn: parent; spacing: 8
                            Text { text: "󰑐"; color: Theme.accentSoft; font.family: Theme.fontMono; font.pixelSize: 15 }
                            Text { text: "Recargar Hyprland"; color: Theme.ink; font.pixelSize: 12; font.bold: true }
                        }
                        MouseArea { id: rlM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["hyprctl", "reload"]) }
                    }
                }
            }
        }
    }
}
