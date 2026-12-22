import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./components"

ShellRoot {
    id: root

    property bool clankerOpen: false
    property bool calendarOpen: false
    property bool powerOpen: false
    property bool shortcutsOpen: false
    property bool displayOpen: false

    readonly property var primaryScreen: SystemService.resolvePrimaryScreen(Quickshell.screens)

    // Auto-close open popups whenever user focuses another window or switches workspace
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name || "";
            if (n === "activewindow" || n === "activewindowv2" || n === "workspace" || n === "focusedmon") {
                if (root.clankerOpen || root.calendarOpen || root.powerOpen || root.shortcutsOpen || root.displayOpen) {
                    root.closeAllPopups();
                }
            }
        }
    }

    function closeAllPopups() {
        clankerOpen = false;
        calendarOpen = false;
        powerOpen = false;
        shortcutsOpen = false;
        displayOpen = false;
    }

    function toggleClanker() {
        const next = !clankerOpen;
        closeAllPopups();
        clankerOpen = next;
        if (next) {
            SystemService.refreshAllClanker(false);
        }
    }

    function toggleCalendar() {
        const next = !calendarOpen;
        closeAllPopups();
        calendarOpen = next;
    }

    function togglePower() {
        const next = !powerOpen;
        closeAllPopups();
        powerOpen = next;
    }

    function toggleShortcuts() {
        const next = !shortcutsOpen;
        closeAllPopups();
        shortcutsOpen = next;
    }

    function toggleDisplay() {
        const next = !displayOpen;
        closeAllPopups();
        displayOpen = next;
        if (next) {
            SystemService.brightnessCommand("status");
        }
    }

    // IPC endpoints used by scripts/clanker-toggle.sh, scripts/theme-apply.sh & keybinds
    IpcHandler {
        target: "clanker"
        function toggle(): void {
            root.toggleClanker();
        }
        function close(): void {
            root.clankerOpen = false;
        }
    }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void {
            root.toggleShortcuts();
        }
        function close(): void {
            root.shortcutsOpen = false;
        }
    }

    IpcHandler {
        target: "theme"
        function reload(): void {
            Theme.reload();
        }
    }

    IpcHandler {
        target: "alttab"
        function next(): void {
            alttabOverlay.step(1);
        }
        function prev(): void {
            alttabOverlay.step(-1);
        }
        function accept(): void {
            alttabOverlay.accept();
        }
        function cancel(): void {
            alttabOverlay.cancel();
        }
    }

    // 120 Hz click-through per-monitor brightness & warm-filter overlay
    ScreenDimmer {}

    // Flat OLED top bar — strictly on primary 4K monitor only (NO notch)
    Bar {
        targetScreen: root.primaryScreen
        clankerOpen: root.clankerOpen
        calendarOpen: root.calendarOpen
        powerOpen: root.powerOpen
        shortcutsOpen: root.shortcutsOpen
        displayOpen: root.displayOpen
        onClankerRequested: root.toggleClanker()
        onCalendarRequested: root.toggleCalendar()
        onPowerRequested: root.togglePower()
        onShortcutsRequested: root.toggleShortcuts()
        onDisplayRequested: root.toggleDisplay()
    }

    // Animated Clanker IA dropdown
    ClankerPanel {
        targetScreen: root.primaryScreen
        shown: root.clankerOpen
        onCloseRequested: root.clankerOpen = false
    }

    // Compact animated calendar dropdown
    CalendarPopup {
        targetScreen: root.primaryScreen
        shown: root.calendarOpen
        onCloseRequested: root.calendarOpen = false
    }

    // Keybinds cheatsheet dropdown
    ShortcutsPopup {
        targetScreen: root.primaryScreen
        shown: root.shortcutsOpen
        onCloseRequested: root.shortcutsOpen = false
    }

    // Per-monitor brightness & contrast popup
    DisplayPopup {
        targetScreen: root.primaryScreen
        shown: root.displayOpen
        onCloseRequested: root.displayOpen = false
    }

    // Compact power menu dropdown
    PowerMenu {
        targetScreen: root.primaryScreen
        shown: root.powerOpen
        onCloseRequested: root.powerOpen = false
    }

    // Native 120 Hz Windows-style Alt+Tab overlay
    AltTabOverlay {
        id: alttabOverlay
        targetScreen: root.primaryScreen
    }
}
