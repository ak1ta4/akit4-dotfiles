import QtQuick
import ".."

Item {
    id: gauge

    property int value: 0
    property string sublabel: "USADO"
    property int size: 88
    property int strokeWidth: 7
    property color ringColor: Theme.accent
    property color trackColor: Theme.surfaceHover

    implicitWidth: size
    implicitHeight: size

    onValueChanged: canvas.requestPaint()
    onRingColorChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width / 2;
            const cy = height / 2;
            const r = Math.min(cx, cy) - gauge.strokeWidth / 2 - 2;
            const pct = Math.max(0, Math.min(100, gauge.value)) / 100.0;

            ctx.lineWidth = gauge.strokeWidth;
            ctx.lineCap = "round";

            // Background track
            ctx.beginPath();
            ctx.strokeStyle = gauge.trackColor;
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
            ctx.stroke();

            // Active arc
            if (pct > 0.005) {
                const start = -Math.PI / 2;
                const end = start + Math.PI * 2 * pct;
                ctx.beginPath();
                ctx.strokeStyle = gauge.ringColor;
                ctx.arc(cx, cy, r, start, end, false);
                ctx.stroke();
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.max(0, gauge.value) + "%"
            color: Theme.ink
            font.family: Theme.fontMono
            font.pixelSize: Math.round(gauge.size * 0.22)
            font.bold: true
        }

        Text {
            visible: gauge.sublabel.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: gauge.sublabel
            color: Theme.inkDim
            font.family: Theme.fontMono
            font.pixelSize: 9
        }
    }
}
