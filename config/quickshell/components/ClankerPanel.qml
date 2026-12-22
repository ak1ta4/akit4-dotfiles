import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: panel

    property var targetScreen: null
    property bool shown: false

    signal closeRequested()

    screen: targetScreen
    visible: targetScreen !== null && (shown || slideAnim.running)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cachyos-clanker-panel"

    // Full-screen transparent backdrop: clicking anywhere outside closes the panel immediately
    MouseArea {
        anchors.fill: parent
        enabled: panel.shown
        onClicked: panel.closeRequested()
    }

    Rectangle {
        id: card
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 6
            rightMargin: 12
        }
        width: 376
        height: contentCol.implicitHeight + 28
        radius: 14
        clip: true
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.96)
        border.width: 1
        border.color: Theme.borderActive

        // Prevent clicks inside the card from hitting the outside close backdrop
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        opacity: panel.shown ? 1.0 : 0.0
        transform: Translate {
            id: slideTransform
            y: panel.shown ? 0 : -14

            Behavior on y {
                NumberAnimation {
                    id: slideAnim
                    duration: 220
                    easing.type: Easing.OutExpo
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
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

            // Clean Header (no kanji, no "CLANKER IA")
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "󰚩"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                }

                Text {
                    text: "IA & GPU"
                    color: Theme.ink
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    Layout.fillWidth: true
                }

                // Manual Refresh button
                Rectangle {
                    implicitWidth: 58
                    implicitHeight: 22
                    radius: 4
                    color: refreshMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "Sync"
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemService.refreshAllClanker(true)
                    }
                }

                // Close button
                Rectangle {
                    implicitWidth: 22
                    implicitHeight: 22
                    radius: 4
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.closeRequested()
                    }
                }
            }

            // 1. GPU Telemetry Block
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: gpuCol.implicitHeight + 18
                radius: 6
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: gpuCol
                    anchors {
                        fill: parent
                        margins: 9
                    }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: SystemService.gpuName
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Text {
                            text: SystemService.gpuAvailable
                                ? (SystemService.gpuTempC + "°C · " + SystemService.gpuPowerW + "W")
                                : "Offline"
                            color: SystemService.gpuTempC >= 78 ? Theme.warn : Theme.accentSoft
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    // VRAM progress bar
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Theme.surfaceAlt

                        Rectangle {
                            height: parent.height
                            radius: 3
                            width: Math.max(0, Math.min(parent.width, parent.width * (SystemService.gpuVramPct / 100.0)))
                            color: SystemService.gpuVramPct >= 88 ? Theme.danger : Theme.accent

                            Behavior on width {
                                NumberAnimation { duration: 240; easing.type: Easing.OutExpo }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: SystemService.gpuAvailable
                                ? ("VRAM " + SystemService.gpuVramUsedMb + " / " + SystemService.gpuVramTotalMb + " MB (" + SystemService.gpuVramPct + "%)")
                                : (SystemService.gpuReason || "nvidia-smi unavailable")
                            color: Theme.inkMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: SystemService.gpuAvailable
                            text: "GPU " + SystemService.gpuUtilPct + "%"
                            color: Theme.inkMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }
                }
            }

            // 2. Local AI (Tintero) Control Block
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: tinteroCol.implicitHeight + 18
                radius: 6
                color: Theme.surface
                border.width: 1
                border.color: SystemService.tinteroActive ? Theme.ok : Theme.border

                ColumnLayout {
                    id: tinteroCol
                    anchors {
                        fill: parent
                        margins: 9
                    }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true

                        Rectangle {
                            width: 7
                            height: 7
                            radius: 4
                            color: SystemService.tinteroActive
                                ? Theme.ok
                                : (SystemService.tinteroInstalled ? Theme.warn : Theme.inkDim)
                        }

                        Text {
                            text: "Modelo Local (llama.cpp)"
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        // Start / Stop Toggle Button
                        Rectangle {
                            implicitWidth: 68
                            implicitHeight: 22
                            radius: 4
                            opacity: SystemService.tinteroInstalled ? 1.0 : 0.45
                            color: SystemService.tinteroActive
                                ? Theme.accentDim
                                : (tinteroBtnMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                            border.width: 1
                            border.color: SystemService.tinteroActive ? Theme.accent : Theme.border

                            Text {
                                anchors.centerIn: parent
                                text: !SystemService.tinteroInstalled
                                    ? "N/A"
                                    : (SystemService.tinteroActive ? "Stop" : "Start")
                                color: Theme.ink
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                id: tinteroBtnMouse
                                anchors.fill: parent
                                enabled: SystemService.tinteroInstalled
                                hoverEnabled: true
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: SystemService.toggleTintero()
                            }
                        }
                    }

                    // Model quantization selector (Q4_K_M vs IQ3_XXS)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "q4",  label: "Qwen4 Q4_K_M" },
                                { id: "iq3", label: "Qwen4 IQ3_XXS" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool selected: SystemService.tinteroProfile === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 24
                                radius: 6
                                color: selected
                                    ? Theme.accentDim
                                    : (mMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
                                border.width: 1
                                border.color: selected ? Theme.accent : Theme.border

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: selected ? Theme.accentSoft : Theme.inkMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: selected
                                }

                                MouseArea {
                                    id: mMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!selected) SystemService.setTinteroModel(modelData.id);
                                    }
                                }
                            }
                        }
                    }

                    // Live Gen / Prefill / MTP metrics pills
                    RowLayout {
                        visible: SystemService.tinteroActive
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: SystemService.tinteroBusy ? Theme.accent : Theme.border

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "GEN"
                                    color: Theme.inkDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: SystemService.tinteroGenTps + " t/s"
                                    color: Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: Theme.border

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "PREFILL"
                                    color: Theme.inkDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: SystemService.tinteroPromptTps + " t/s"
                                    color: Theme.ok
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 70
                            implicitHeight: 36
                            radius: 6
                            color: Theme.surfaceAlt
                            border.width: 1
                            border.color: Theme.border

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "MTP"
                                    color: Theme.inkDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: SystemService.tinteroMtpPct + "%"
                                    color: Theme.accentSoft
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }
                    }

                    // Live Dual Sparkline Graph (Gen tok/s in accent + Prefill tok/s in green)
                    Rectangle {
                        visible: SystemService.tinteroActive
                        Layout.fillWidth: true
                        implicitHeight: 48
                        radius: 6
                        color: Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border
                        clip: true

                        Canvas {
                            id: tpsChart
                            anchors.fill: parent
                            anchors.margins: 4

                            property var genData: SystemService.tinteroGenHist
                            property var preData: SystemService.tinteroPrefillHist
                            property color accentCol: Theme.accent
                            property color okCol: Theme.ok
                            property color gridCol: Theme.border

                            onGenDataChanged: requestPaint()
                            onPreDataChanged: requestPaint()
                            onAccentColChanged: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);

                                // Subtle horizontal grid lines
                                ctx.strokeStyle = gridCol;
                                ctx.lineWidth = 1;
                                for (let g = 1; g <= 2; g++) {
                                    const gy = Math.round((height / 3) * g) + 0.5;
                                    ctx.beginPath();
                                    ctx.moveTo(0, gy);
                                    ctx.lineTo(width, gy);
                                    ctx.stroke();
                                }

                                function drawSeries(arr, strokeColor, fillAlpha) {
                                    if (!arr || arr.length === 0) return;
                                    let maxVal = 10;
                                    for (let i = 0; i < arr.length; i++) {
                                        if (arr[i] > maxVal) maxVal = arr[i];
                                    }
                                    maxVal = maxVal * 1.15;

                                    const pts = arr.length === 1 ? [arr[0], arr[0]] : arr;
                                    const stepX = width / Math.max(1, pts.length - 1);

                                    ctx.beginPath();
                                    for (let i = 0; i < pts.length; i++) {
                                        const x = i * stepX;
                                        const y = height - Math.max(2, (pts[i] / maxVal) * (height - 4));
                                        if (i === 0) ctx.moveTo(x, y);
                                        else ctx.lineTo(x, y);
                                    }
                                    ctx.strokeStyle = strokeColor;
                                    ctx.lineWidth = 1.8;
                                    ctx.stroke();

                                    if (fillAlpha > 0) {
                                        ctx.lineTo(width, height);
                                        ctx.lineTo(0, height);
                                        ctx.closePath();
                                        ctx.fillStyle = Qt.rgba(strokeColor.r, strokeColor.g, strokeColor.b, fillAlpha);
                                        ctx.fill();
                                    }
                                }

                                // Prefill curve (subtle green) + Gen curve (accent + area fill)
                                drawSeries(preData, okCol, 0.08);
                                drawSeries(genData, accentCol, 0.22);
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideMiddle
                        text: SystemService.tinteroModel + " · :" + SystemService.tinteroPort
                        color: Theme.inkDim
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }
            }

            // 3. Optional AI Quota / Activity Block
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: quotaCol.implicitHeight + 16
                radius: 6
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: quotaCol
                    anchors {
                        fill: parent
                        margins: 8
                    }
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: SystemService.quotaProvider
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Text {
                            text: SystemService.quotaConfigured ? (SystemService.quotaOk ? "OK" : "ERR") : "Optional"
                            color: SystemService.quotaConfigured
                                ? (SystemService.quotaOk ? Theme.ok : Theme.warn)
                                : Theme.inkDim
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        visible: SystemService.quotaConfigured && SystemService.quotaPct > 0
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Theme.surfaceAlt

                        Rectangle {
                            height: parent.height
                            radius: 2
                            width: parent.width * (SystemService.quotaPct / 100.0)
                            color: Theme.accentSoft

                            Behavior on width {
                                NumberAnimation { duration: 240; easing.type: Easing.OutExpo }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: SystemService.quotaSummary
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }
            }

            // 4. OpenCode Go Quota Block (5h / 7d / 30d)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: ocCol.implicitHeight + 16
                radius: 6
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: ocCol
                    anchors {
                        fill: parent
                        margins: 8
                    }
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: !SystemService.opencodeConfigured
                                ? Theme.inkDim
                                : (SystemService.opencodeOk ? Theme.ok : Theme.warn)
                        }

                        Text {
                            text: "OpenCode Go"
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Text {
                            text: SystemService.opencodeConfigured
                                ? (SystemService.opencodeOk ? "OK" : "ERR")
                                : "Sin clave"
                            color: SystemService.opencodeConfigured
                                ? (SystemService.opencodeOk ? Theme.ok : Theme.warn)
                                : Theme.inkDim
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        visible: SystemService.opencode5hPct >= 0 || SystemService.opencode7dPct >= 0
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Theme.surfaceAlt

                        Rectangle {
                            height: parent.height
                            radius: 2
                            width: parent.width * (Math.max(0, SystemService.opencode5hPct, SystemService.opencode7dPct) / 100.0)
                            color: Math.max(SystemService.opencode5hPct, SystemService.opencode7dPct) >= 85 ? Theme.danger : Theme.accentSoft

                            Behavior on width {
                                NumberAnimation { duration: 240; easing.type: Easing.OutExpo }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: SystemService.opencodeSummary
                        color: Theme.inkMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
