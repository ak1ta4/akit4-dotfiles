import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// 120 Hz click-through warm night-filter overlay (brightness is controlled in hardware via DDC/CI
// when ddcutil is available, avoiding double-dimming and any software flashes).
Variants {
    model: Quickshell.screens

    PanelWindow {
        required property var modelData

        readonly property int bPct: SystemService.brightnessForScreen(modelData.name)
        readonly property int wPct: SystemService.warmthForScreen(modelData.name)
        readonly property real dimAlpha: SystemService.hardwareBrightness
            ? 0.0
            : Math.max(0.0, Math.min(0.85, ((100 - bPct) / 100.0) * 0.85))
        readonly property real warmAlpha: Math.max(0.0, Math.min(0.28, (wPct / 100.0) * 0.28))

        screen: modelData
        visible: dimAlpha > 0.005 || warmAlpha > 0.005

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusiveZone: 0
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "cachyos-screen-dimmer"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        // Software fallback dimmer (only active when ddcutil hardware control is unavailable)
        Rectangle {
            anchors.fill: parent
            visible: dimAlpha > 0.005
            color: Qt.rgba(0, 0, 0, dimAlpha)
        }

        // Subtle warm eye-comfort filter layer
        Rectangle {
            anchors.fill: parent
            visible: warmAlpha > 0.005
            color: Qt.rgba(1.0, 0.56, 0.12, warmAlpha)
        }
    }
}
