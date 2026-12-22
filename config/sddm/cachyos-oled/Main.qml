import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: config.BackgroundColor || "#000000"

    readonly property color colBg: config.BackgroundColor || "#000000"
    readonly property color colSurface: config.SurfaceColor || "#08080c"
    readonly property color colSurfaceAlt: config.SurfaceAltColor || "#111118"
    readonly property color colBorder: config.BorderColor || "#1e1e26"
    readonly property color colAccent: config.AccentColor || "#f03a65"
    readonly property color colAccentSoft: config.AccentSoftColor || "#ff9eb5"
    readonly property color colText: config.TextColor || "#f4f4f6"
    readonly property color colMuted: config.MutedColor || "#8a8a98"
    readonly property color colDanger: config.DangerColor || "#ff5c7c"
    readonly property string uiFont: config.FontFamily || "Inter"

    property string statusMessage: ""
    property bool loggingIn: false
    property date currentTime: new Date()

    function submitLogin() {
        var user = userField.text.trim()
        if (user.length === 0) {
            statusMessage = "Introduce un usuario"
            userField.forceActiveFocus()
            return
        }
        statusMessage = ""
        loggingIn = true
        var sessIdx = sessionBox.currentIndex >= 0 ? sessionBox.currentIndex : 0
        sddm.login(user, passwordField.text, sessIdx)
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.loggingIn = false
            root.statusMessage = "Contrasena incorrecta"
            passwordField.text = ""
            passwordField.forceActiveFocus()
        }
        function onLoginSucceeded() {
            root.loggingIn = false
            root.statusMessage = ""
        }
    }

    Component.onCompleted: {
        if (userField.text.trim().length > 0) {
            passwordField.forceActiveFocus()
        } else {
            userField.forceActiveFocus()
        }

        var idx = sessionModel.lastIndex
        if (idx < 0 || idx >= sessionBox.count) {
            var hyprIdx = sessionBox.find("Hyprland", Qt.MatchContains)
            idx = hyprIdx >= 0 ? hyprIdx : 0
        }
        if (sessionBox.count > 0) {
            sessionBox.currentIndex = idx
        }
    }

    // Centered clock + login card
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 24
        width: Math.min(380, parent.width - 48)

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatTime(root.currentTime, "HH:mm")
                color: root.colText
                font.family: root.uiFont
                font.pixelSize: 54
                font.weight: Font.Light
                font.letterSpacing: 2
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDate(root.currentTime, "dddd, d MMMM")
                color: root.colMuted
                font.family: root.uiFont
                font.pixelSize: 13
                font.letterSpacing: 0.6
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: cardCol.implicitHeight + 48
            radius: 10
            color: root.colSurface
            border.color: root.colBorder
            border.width: 1

            ColumnLayout {
                id: cardCol
                anchors.fill: parent
                anchors.margins: 24
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "\u685c"
                        color: root.colAccent
                        font.family: root.uiFont
                        font.pixelSize: 16
                    }

                    Text {
                        text: "cachyos-oled"
                        color: root.colMuted
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.letterSpacing: 1.2
                        Layout.fillWidth: true
                    }
                }

                // Username input
                TextField {
                    id: userField
                    Layout.fillWidth: true
                    implicitHeight: 40
                    text: userModel.lastUser || ""
                    placeholderText: "Usuario"
                    placeholderTextColor: root.colMuted
                    color: root.colText
                    font.family: root.uiFont
                    font.pixelSize: 14
                    leftPadding: 12
                    rightPadding: 12
                    selectByMouse: true
                    enabled: !root.loggingIn
                    background: Rectangle {
                        radius: 6
                        color: root.colSurfaceAlt
                        border.width: 1
                        border.color: userField.activeFocus ? root.colAccent : root.colBorder
                    }
                    Keys.onReturnPressed: passwordField.forceActiveFocus()
                    Keys.onEnterPressed: passwordField.forceActiveFocus()
                }

                // Password input
                TextField {
                    id: passwordField
                    Layout.fillWidth: true
                    implicitHeight: 40
                    echoMode: TextInput.Password
                    placeholderText: "Contrasena"
                    placeholderTextColor: root.colMuted
                    color: root.colText
                    font.family: root.uiFont
                    font.pixelSize: 14
                    leftPadding: 12
                    rightPadding: 12
                    enabled: !root.loggingIn
                    background: Rectangle {
                        radius: 6
                        color: root.colSurfaceAlt
                        border.width: 1
                        border.color: passwordField.activeFocus ? root.colAccent : root.colBorder
                    }
                    Keys.onReturnPressed: root.submitLogin()
                    Keys.onEnterPressed: root.submitLogin()
                }

                // Session selector
                ComboBox {
                    id: sessionBox
                    Layout.fillWidth: true
                    implicitHeight: 36
                    model: sessionModel
                    textRole: "name"
                    enabled: !root.loggingIn
                    font.family: root.uiFont
                    font.pixelSize: 12

                    contentItem: Text {
                        leftPadding: 12
                        rightPadding: 28
                        text: sessionBox.displayText || "Hyprland"
                        font: sessionBox.font
                        color: root.colMuted
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }

                    background: Rectangle {
                        radius: 6
                        color: root.colBg
                        border.width: 1
                        border.color: sessionBox.activeFocus ? root.colAccent : root.colBorder
                    }

                    popup: Popup {
                        y: sessionBox.height + 4
                        width: sessionBox.width
                        padding: 4
                        background: Rectangle {
                            radius: 6
                            color: root.colSurface
                            border.width: 1
                            border.color: root.colBorder
                        }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: sessionBox.popup.visible ? sessionBox.delegateModel : null
                            currentIndex: sessionBox.highlightedIndex
                        }
                    }

                    delegate: ItemDelegate {
                        width: sessionBox.width - 8
                        contentItem: Text {
                            text: model.name
                            color: highlighted ? root.colAccentSoft : root.colText
                            font.family: root.uiFont
                            font.pixelSize: 12
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        background: Rectangle {
                            radius: 4
                            color: highlighted ? root.colSurfaceAlt : "transparent"
                        }
                        highlighted: sessionBox.highlightedIndex === index
                    }
                }

                // Status / error message
                Text {
                    Layout.fillWidth: true
                    visible: root.statusMessage.length > 0
                    text: root.statusMessage
                    color: root.colDanger
                    font.family: root.uiFont
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }

                // Login button
                Button {
                    id: loginBtn
                    Layout.fillWidth: true
                    implicitHeight: 40
                    text: root.loggingIn ? "Iniciando..." : "Entrar"
                    enabled: !root.loggingIn
                    onClicked: root.submitLogin()

                    contentItem: Text {
                        text: loginBtn.text
                        font.family: root.uiFont
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: "#ffffff"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    background: Rectangle {
                        radius: 6
                        color: loginBtn.down ? root.colAccentSoft : (loginBtn.hovered ? "#ff4c75" : root.colAccent)
                    }
                }
            }
        }
    }

    // Minimal power controls (bottom-right)
    RowLayout {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        spacing: 12

        Button {
            visible: sddm.canSuspend
            text: "Suspender"
            onClicked: sddm.suspend()
            contentItem: Text {
                text: parent.text
                color: parent.hovered ? root.colText : root.colMuted
                font.family: root.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: 6
                color: parent.hovered ? root.colSurfaceAlt : "transparent"
                border.color: parent.hovered ? root.colBorder : "transparent"
                border.width: 1
            }
        }

        Button {
            visible: sddm.canReboot
            text: "Reiniciar"
            onClicked: sddm.reboot()
            contentItem: Text {
                text: parent.text
                color: parent.hovered ? root.colText : root.colMuted
                font.family: root.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: 6
                color: parent.hovered ? root.colSurfaceAlt : "transparent"
                border.color: parent.hovered ? root.colBorder : "transparent"
                border.width: 1
            }
        }

        Button {
            visible: sddm.canPowerOff
            text: "Apagar"
            onClicked: sddm.powerOff()
            contentItem: Text {
                text: parent.text
                color: parent.hovered ? root.colDanger : root.colMuted
                font.family: root.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: 6
                color: parent.hovered ? root.colSurfaceAlt : "transparent"
                border.color: parent.hovered ? root.colBorder : "transparent"
                border.width: 1
            }
        }
    }
}
