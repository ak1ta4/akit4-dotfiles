import QtQuick
import ".."

Item {
    id: icon

    property int size: 13
    property color color: Theme.accent

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    onColorChanged: c.requestPaint()
    onSizeChanged: c.requestPaint()

    Canvas {
        id: c
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width;
            const h = height;
            const cx = w / 2;
            const cy = h / 2;
            const r = Math.min(w, h) * 0.48;
            const q = r * 0.22;

            // Symmetrical 4-point Gemini sparkle centered exactly at (cx, cy)
            ctx.beginPath();
            ctx.moveTo(cx, cy - r);
            ctx.quadraticCurveTo(cx + q, cy - q, cx + r, cy);
            ctx.quadraticCurveTo(cx + q, cy + q, cx, cy + r);
            ctx.quadraticCurveTo(cx - q, cy + q, cx - r, cy);
            ctx.quadraticCurveTo(cx - q, cy - q, cx, cy - r);
            ctx.closePath();
            ctx.fillStyle = icon.color;
            ctx.fill();
        }
    }
}
